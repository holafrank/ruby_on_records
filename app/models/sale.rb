class Sale < ApplicationRecord
  # === Relaciones === #

  # Una Venta es ejecutada por un Usuario Vendedor
  belongs_to :user
  # Una Venta es comprada por un Cliente
  belongs_to :client

  # The belongs_to association says that this model's table contains a column which represents a reference to another table.
  # This can be used to set up one-to-one or one-to-many relations, depending on the setup.
  # When used alone, belongs_to produces a one-directional one-to-one relationship.
  # Therefore each book in the above example "knows" its author, but the authors don't know about their books.
  # https://guides.rubyonrails.org/association_basics.html#belongs-to

  # Una Venta contiene varios Items
  has_many :items, dependent: :destroy

  # === Nested Attributes === #
  accepts_nested_attributes_for :items, reject_if: :all_blank, allow_destroy: true

  # A has_many association (...) indicates a one-to-many relationship with another model.
  # You'll often find this association on the "other side" of a belongs_to association.
  # This association indicates that each instance of the model has zero or more instances of another model.
  # https://guides.rubyonrails.org/association_basics.html#has-many

  # === Validadores === #

  # :cancelled ::= Venta cancelada (True) o no (False)
  validates :cancelled, inclusion: { in: [ true, false ] }

  # :total ::= Total a pagar de una Venta
  validates :total, presence: true, numericality: { greater_than_or_equal_to: 0 }

  validates :user, presence: true

  validates :client, presence: true

  validate :stock_available, if: :all_valid_items

  # === Callbacks === #
  before_validation :set_defaults, :unify_items
  before_save :calculate_total, :decrease_items_stock
  after_save :calculate_total_reload


  # === Scopes === #

  scope :valid_sales, -> { where(cancelled: false) }

  scope :client_sales, ->(client) { where(client: client).order(:created_at) }

  scope :valid_sales_with_disk, ->(disk_id) { joins(:items).where(items: { disk_id: disk_id }).where(cancelled: false) }

  scope :all_sales_with_disk, ->(disk_id) { joins(:items).where(items: { disk_id: disk_id }) }

  # === Scopes - Períodos === #

  scope :grouped_by_period, ->(from, to, granularity = :day) {
    if from && to
      if granularity == :month
        group_by_month(:created_at, range: from..to)
      else
        group_by_day(:created_at, range: from..to)
      end
    else
      group_by_month(:created_at)
    end
  }

  scope :grouped_by_period_with_items, ->(from, to, granularity = :day) {
    if from && to
      if granularity == :month
        group_by_month("sales.created_at", range: from..to)
      else
        group_by_day("sales.created_at", range: from..to)
      end
    else
      group_by_month("sales.created_at")
    end
  }

    # === Scopes - Métricas === #

    # data: @data_recaudacion_por_periodo
    scope :income_in_period, ->(from, to, granularity = :day) { grouped_by_period(from, to, granularity).sum(:total) }

    # data: @data_cantidad_de_ventas_por_periodo
    scope :sales_count_in_period, ->(from, to, granularity = :day) { grouped_by_period(from, to, granularity).count }

    # data: @data_cantidad_de_productos_vendidos
    scope :valid_sales_with_items, -> { valid_sales.joins(:items) }

    scope :products_sold_in_period, ->(from, to, granularity = :day) {
      valid_sales_with_items.grouped_by_period_with_items(from, to, granularity).sum(:amount)
    }


    # === Scopes - Filtros generales === #

    scope :valid_sales_genre_filter, ->(genre_id) {
      valid_sales.joins(items: { disk: :genres }).where(genres: { id: genre_id }) if genre_id.present?
    }

    scope :valid_sales_state_filter, ->(state) {
      valid_sales.joins(items: :disk).merge(Disk.state_filter(state)) if state.present? && %w[Nuevo Usado].include?(state)
    }

    scope :valid_sales_format_filter, ->(format) {
      valid_sales.joins(items: :disk).merge(Disk.format_filter(format)) if format.present? && %w[CD Vinilo].include?(format)
    }

    scope :valid_sales_seller_filter, ->(user_id) { where(user: user_id) if user_id.present? }


    # === Scopes - Análisis === #

    scope :items_sold_by_format, -> { joins(items: :disk).group(:format).count }
  # scope :items_sold_by_genre, -> { joins(items: :disk).group(:genre).count }

  # === Métodos de instancia === #

  def sale_contents
    items.includes(:disk)
  end

  def created_at_local_time
    self.created_at - Time.parse("03:00:00").seconds_since_midnight.seconds
  end

  def cancelled?
    self.cancelled
  end

  def cancel
    ActiveRecord::Base.transaction do
      self.cancelled = true
      self.revert_items_stock
      self.total = 0.0
      save!
    end
    true
    rescue ActiveRecord::RecordInvalid => e
      errors.add(:base, "#{e.message}")
      false
  end

  # Crea un hash para unificar dentro de una misma venta a todos los discos iguales dentro del mismo item.
  def group_items
    hash = Hash.new(0)
    items.each do |item|
      hash[item.disk] += item.amount
    end
    hash
  end

  # Antes de validar (before_validation), se unifican todos los discos iguales bajo el mismo item.
  # Para eso primero hay que borrar los items que fueron buildeados o persistidos,
  # y luego reemplazados por los items unificados en grouped_items.
  def unify_items
    grouped_items = group_items()

    items.destroy_all if persisted?
    items.clear

    grouped_items.each do |id, total_amount|
      items.build(
        disk: id,
        amount: total_amount
      )
    end
  end

  def decrease_items_stock
    ActiveRecord::Base.transaction do
      items.each do |item|
        item.decrease_stock!
      end
    end
  end

  def revert_items_stock
    ActiveRecord::Base.transaction do
      items.each do |item|
        item.revert_stock!
      end
    end
  end

  def destroy_all_items
    items.destroy_all
    items.clear
  end

  def valid_for_update?
    self.valid? && all_valid_items && stock_available
  end

  private

  def all_valid_items
    return false if items.nil? || items.empty?
    check = true
    items.all? do |item|
      check = check && item.disk_id.present?
    end
    check
  end

  def stock_available
    items.all? do |item|
      check = item.disk_id.present? && item.enough_stock?
      errors.add(:stock, "La venta excede el stock disponible. El stock actual de '#{item.disk.title}' es de #{item.disk.stock} copia/s") unless check
      return check
    end
  end

  def set_defaults
    self.total ||= 0
    self.cancelled ||= false
  end

  def calculate_total
    self.total = items.sum(&:price)
  end

  def calculate_total_reload
    self.total = items.reload.sum(&:price)
  end
end
