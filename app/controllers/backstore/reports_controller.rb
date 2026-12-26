class Backstore::ReportsController < ApplicationController
  before_action :authorize_user
  before_action :set_sales

  # Funcionalidades requeridas
  # El módulo de reportes deberá incluir:
  #
  # Métricas obligatorias
  # •  Total recaudado en un período [*]
  # •  Cantidad de ventas realizadas [*]
  # •  Promedio de importe por venta [*]
  # •  Cantidad de productos vendidos [*]
  #
  # Análisis de ventas
  #   Específico de los productos!!
  # • Ventas por tipo de producto (CD / Vinilo) [*] [ ] (ya está en métricas... hacer algo parecido a lo que esta en métricas (cant. productos) pero con un grafico de torta que muestre porcentajes. Y además de la cantidad de productos para cada género, podría poner el total recaudado por género, analizando por item en vez de por venta.)
  # • Ventas por género musical [*] [ ] (ya está en métricas...)
  # • Top 5 productos más vendidos
  #
  # Visualizaciones (gráficos)
  # Se deberán incluir al menos:
  # • Gráfico de líneas → evolución de ventas en el tiempo [*]
  # • Gráfico de barras → productos más vendidos
  # • Gráfico de torta o donut → distribución por tipo o género
  #
  # Filtros obligatorios
  # El usuario debe poder filtrar los reportes por:
  # • Fecha desde / hasta [*]
  # • Tipo de producto [*]
  # • Género [*]
  # • (Opcional recomendado) empleado que realizó la venta [*]
  #
  # Consideraciones importantes
  # • No deben incluirse ventas canceladas en los cálculos
  # • Los datos deben provenir exclusivamente del sistema desarrollado
  # • Debe existir una sección de reportes separada de la gestión de ventas
  # • Los gráficos deben ser claros, legibles y correctamente rotulados
  # • Se deben mostrar tanto valores numéricos como visuales
  #
  # Requisitos de entrega
  # • Datos de prueba (seed) que permitan visualizar correctamente los reportes
  # • README explicando:
  #   • cómo acceder al módulo
  #   • qué métricas se muestran
  #   • cómo generar datos de prueba
  #

  def index
  end

  def metrics
    @genres = Genre.all
    @all_users = User.not_suspended

    @vendedor = @all_users.find_by(id: params[:user_id]).full_name if params[:user_id].present?
    @genero = @genres.find_by(id: params[:genre]).genre_name if params[:genre].present?

    @sales = @sales.valid_sales_genre_filter(params[:genre])
    @sales = @sales.valid_sales_state_filter(params[:state])
    @sales = @sales.valid_sales_format_filter(params[:format])
    @sales = @sales.valid_sales_seller_filter(params[:user_id])

    # •  Total recaudado en un período
    @data_recaudacion_por_periodo = total_recaudado(params.dig(:recaudacion, :period), @sales)
    @total_recaudacion_por_periodo = @data_recaudacion_por_periodo.values.sum

    # •  Cantidad de ventas realizadas
    @data_cantidad_de_ventas_por_periodo = cantidad_ventas(params.dig(:ventas, :period), @sales)
    @total_cantidad_de_ventas_por_periodo = @data_cantidad_de_ventas_por_periodo.values.sum

    # •  Cantidad de productos vendidos
    @data_cantidad_de_productos_vendidos = cantidad_productos(params.dig(:productos, :period), @sales)
    @total_cantidad_de_productos_vendidos = @data_cantidad_de_productos_vendidos.values.sum

    # •  Promedio de importe por venta
    @data_promedio_de_importe_por_venta = promedio_importe(params.dig(:promedio, :period), @sales)
  end

  def analysis
    @data = { "2026-01-01" => 5, "2026-02-01" => 8, "2026-03-01" => 12, "2026-04-01" => 15, "2026-05-01" => 10, "2026-06-01" => 9 }
  end

  private

  def set_sales
    @sales = Sale.valid_sales
  end

  def authorize_user
    authorize! :read, Sale
  end

  def total_recaudado(params, sales)
    case params
    when "last_week"
      sales.last_week_income
    when "last_month"
      sales.last_month_income
    when "last_three_months"
      sales.last_three_months_income
    when "last_six_months"
      sales.last_six_months_income
    when "last_year"
      sales.last_year_income
    else
      # default = "all_time"
      sales.all_time_income
    end
  end
end

def cantidad_ventas(params, sales)
  case params
  when "last_week"
    sales.last_week_sales_count
  when "last_month"
    sales.last_month_sales_count
  when "last_three_months"
    sales.last_three_months_sales_count
  when "last_six_months"
    sales.last_six_months_sales_count
  when "last_year"
    sales.last_year_sales_count
  else
    # default = "all_time"
    sales.all_time_sales_count
  end
  end

  def cantidad_productos(params, sales)
    case params
    when "last_week"
      sales.last_week_products_sold
    when "last_month"
      sales.last_month_products_sold
    when "last_three_months"
      sales.last_three_months_products_sold
    when "last_six_months"
      sales.last_six_months_products_sold
    when "last_year"
      sales.last_year_products_sold
    else
      # default = "all_time"
      sales.all_time_products_sold
    end
  end

  def promedio_importe(params, sales)
    case params
    when "last_week"
      cantidad = @sales.last_week_sales_count
      recaudacion = @sales.last_week_income
    when "last_month"
      cantidad = @sales.last_month_sales_count
      recaudacion = @sales.last_month_income
    when "last_three_months"
      cantidad = @sales.last_three_months_sales_count
      recaudacion = @sales.last_three_months_income
    when "last_six_months"
      cantidad = @sales.last_six_months_sales_count
      recaudacion = @sales.last_six_months_income
    when "last_year"
      cantidad = @sales.last_year_sales_count
      recaudacion = @sales.last_year_income
    else
      # default = "all_time"
      cantidad = @sales.all_time_sales_count
      recaudacion = @sales.all_time_income
    end

    merge_sales(recaudacion, cantidad)
  end

  def merge_sales(recaudacion, cantidad)
    recaudacion.merge(cantidad) do |k, recaudacion, cantidad|
      if !cantidad.zero? then
        recaudacion.fdiv(cantidad)
      else
        0
      end
    end
  end

def has_filters?
  params[:genre].present? || params[:state].present? || params[:format].present? || params[:user_id].present?
end

def make_message_format
  if params[:format].present?
    if params[:format] == "Vinilo"
      "En formato #{params[:format].downcase}"
    else
      "En formato #{params[:format]}"
    end
  end
end

def make_message_state
  "#{params[:state] if params[:state].present?}"
end

def make_message_state_plural
  make_message_state + "s"
end

def make_message_seller
  "#{"Vendido por " + @vendedor if params[:user_id].present?}"
end

def make_message_genre
  "#{"Del género " + @genero if params[:genre].present?}"
end


# Parametros de periodo
# params.dig(:recaudacion, :period)
# params.dig(:ventas, :period)
# params.dig(:productos, :period)
# params.dig(:promedio, :period)
