class Backstore::SalesController < ApplicationController
  before_action :set_sale, only: %i[ show destroy ]

  load_and_authorize_resource

  # GET /sales or /sales.json
  def index
    @sales = Sale.all.page(params[:page]).order(created_at: :desc)
  end

  # GET /sales/1 or /sales/1.json
  def show
    @sale_content = @sale.sale_contents
  end

  # GET /sales/new
  def new
    @sale = Sale.new
    @sale.items.build
    @all_clients = Client.latest
    @available_disks = Disk.available_ordered
  end

  # GET /sales/1/edit
  def edit
    @all_clients = Client.latest
    @available_disks = Disk.available_ordered
  end

  # POST /sales or /sales.json
  def create
      @sale = Sale.new(sale_params)
      @sale.user = current_user
      if @sale.save
        @sale.decrease_items_stock
        flash[:notice] = "Venta creada exitosamente"
        redirect_to backstore_sale_path(@sale)
      else
        @all_clients = Client.latest
        @available_disks = Disk.available_ordered
        flash[:error] = "No se pudo concretar la venta"
        render :new, status: :unprocessable_entity
      end
  end

  # PATCH/PUT /sales/1 or /sales/1.json
  def update
    #
    # No se editan las ventas.
    # En vez de editar, se cancela y se hace una nueva.
    #
  end

  # DELETE /sales/1 or /sales/1.json
  def destroy

    # Verificar que no esté ya cancelada
    if @sale.cancelled?
      flash[:warning] = "Esta venta ya está cancelada"
      redirect_to backstore_sale_path(@sale)
      return
    end

    @sale.cancel

    if @sale.save
      flash[:notice] = "Venta cancelada exitosamente"
      redirect_to backstore_sale_path(@sale)
    else
      flash[:error] = "No se pudo cancelar la venta: #{@sale.errors.full_messages.join(', ')}"
      redirect_to backstore_sale_path(@sale)
    end

  end

  def set_available_disks
    @available_disks = Disk.available_ordered
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_sale
      @sale = Sale.find(params.expect(:id))
    end

    # Only allow a list of trusted parameters through.
    def sale_params
      params.require(:sale).permit(
        :client_id,
        items_attributes: [ :id, :disk_id, :amount, :_destroy ]
      )
    end
end
