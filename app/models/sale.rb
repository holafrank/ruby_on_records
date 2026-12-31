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
  before_create :decrease_items_stock
  before_save :calculate_total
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
    scope :valid_sales_with_items, -> { joins(:items) }

    scope :products_sold_in_period, ->(from, to, granularity = :day) {
      valid_sales_with_items.grouped_by_period_with_items(from, to, granularity).sum(:amount)
    }


    # === Scopes - Filtros generales === #

    scope :genre_filter, ->(genre_id) {
      joins(items: { disk: :genres }).where(genres: { id: genre_id }) if genre_id.present?
    }

    scope :state_filter, ->(state) {
      joins(items: :disk).merge(Disk.state_filter(state)) if state.present? && %w[Nuevo Usado].include?(state)
    }

    scope :format_filter, ->(format) {
      joins(items: :disk).merge(Disk.format_filter(format)) if format.present? && %w[CD Vinilo].include?(format)
    }

    scope :seller_filter, ->(user_id) { where(user: user_id) if user_id.present? }


    # === Scopes - Análisis === #

    scope :items_sold_by_format_pie_chart, ->(from = nil, to = nil) {
      if from && to
        joins(items: :disk).where(sales: { created_at: from..to }).group("disks.format").sum("items.amount")
      else
        joins(items: :disk).group("disks.format").sum("items.amount")
      end
    }

    # Devuelve { "CD" => { fecha => count }, "Vinilo" => { fecha => count } }
    # Chartkick lo interpreta como dos series en el mismo line_chart.
    # <%= line_chart Feat.group(:goal_id).group_by_week(:created_at).count %>
    # <%= line_chart [
    #  {name: "Workout", data: {"2026-01-01" => 3, "2026-01-02" => 4}},
    #  {name: "Call parents", data: {"2026-01-01" => 5, "2026-01-02" => 3}}
    # ] %>
    scope :items_sold_by_format_line_chart, ->(from, to, granularity = :day) {
      %w[CD Vinilo].index_with do |format|
        q = joins(items: :disk).where(disks: { format: format })
        q = q.where(sales: { created_at: from..to }) if from && to
        q.grouped_by_period_with_items(from, to, granularity).sum("items.amount")
      end
    }

    # Pie chart: { genre_name => count }. Sin límite — el controlador agrupa "Otros".
    scope :items_sold_by_genre_pie_chart, ->(from = nil, to = nil) {
      q = joins(items: { disk: :genres })
      q = q.where(sales: { created_at: from..to }) if from && to
      q = q.order("SUM(items.amount) DESC")
      q.group("genres.genre_name").sum("items.amount")
    }

    # Top N géneros por cantidad en el período (para line chart).
    scope :top_genres_in_period, ->(from = nil, to = nil, limit = 5) {
      q = joins(items: { disk: :genres })
      q = q.where(sales: { created_at: from..to }) if from && to
      q.group("genres.genre_name")
       .order("SUM(items.amount) DESC")
       .limit(limit)
       .pluck("genres.genre_name")
    }

    # Line chart: { genre_name => { fecha => count } } para los géneros dados.
    scope :items_sold_by_genre_line_chart, ->(genre_names, from = nil, to = nil, granularity = :day) {
      genre_names.index_with do |genre_name|
        q = joins(items: { disk: :genres }).where(genres: { genre_name: genre_name })
        q = q.where(sales: { created_at: from..to }) if from && to
        q.grouped_by_period_with_items(from, to, granularity).sum("items.amount")
      end
    }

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
    if cancelled?
      0.0
    else
      self.total = items.sum(&:price)
    end
  end

  def calculate_total_reload
    self.total = items.reload.sum(&:price)
  end
end
