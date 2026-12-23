class Backstore::ReportsController < ApplicationController
  before_action :authorize_user
  before_action :set_sales

  # Funcionalidades requeridas
  # El módulo de reportes deberá incluir:
  #
  # Métricas obligatorias
  # •  Total recaudado en un período
  # •  Cantidad de ventas realizadas
  # •  Promedio de importe por venta
  # •  Cantidad de productos vendidos
  #
  # Análisis de ventas
  # • Ventas por tipo de producto (CD / Vinilo)
  # • Ventas por género musical
  # • Top 5 productos más vendidos
  #
  # Visualizaciones (gráficos)
  # Se deberán incluir al menos:
  # • Gráfico de líneas → evolución de ventas en el tiempo
  # • Gráfico de barras → productos más vendidos
  # • Gráfico de torta o donut → distribución por tipo o género
  #
  # Filtros obligatorios
  # El usuario debe poder filtrar los reportes por:
  # • Fecha desde / hasta
  # • Tipo de producto
  # • Género
  # • (Opcional recomendado) empleado que realizó la venta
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
    # •  Total recaudado en un período
    case params.dig(:recaudacion, :period)
    when "last_week"
      @data_recaudacion_por_periodo = @sales.last_week_income
    when "last_month"
      @data_recaudacion_por_periodo = @sales.last_month_income
    when "last_three_months"
      @data_recaudacion_por_periodo = @sales.last_three_months_income
    when "last_six_months"
      @data_recaudacion_por_periodo = @sales.last_six_months_income
    when "last_year"
      @data_recaudacion_por_periodo = @sales.last_year_income
    else
      # default = "all_time"
      @data_recaudacion_por_periodo = @sales.all_time_income
    end

    @total_recaudacion_por_periodo = @data_recaudacion_por_periodo.values.sum

     # •  Cantidad de ventas realizadas
     case params.dig(:ventas, :period)
     when "last_week"
       @data_cantidad_de_ventas_por_periodo = @sales.last_week_sales_count
     when "last_month"
       @data_cantidad_de_ventas_por_periodo = @sales.last_month_sales_count
     when "last_three_months"
       @data_cantidad_de_ventas_por_periodo = @sales.last_three_months_sales_count
     when "last_six_months"
       @data_cantidad_de_ventas_por_periodo = @sales.last_six_months_sales_count
     when "last_year"
       @data_cantidad_de_ventas_por_periodo = @sales.last_year_sales_count
     else
       # default = "all_time"
       @data_cantidad_de_ventas_por_periodo = @sales.all_time_sales_count
     end

     # period_sales_count
     @total_cantidad_de_ventas_por_periodo = @data_cantidad_de_ventas_por_periodo.values.sum

     # •  Cantidad de productos vendidos
     case params.dig(:productos, :period)
     when "last_week"
       @data_cantidad_de_productos_vendidos = @sales.last_week_products_sold
     when "last_month"
       @data_cantidad_de_productos_vendidos = @sales.last_month_products_sold
     when "last_three_months"
       @data_cantidad_de_productos_vendidos = @sales.last_three_months_products_sold
     when "last_six_months"
       @data_cantidad_de_productos_vendidos = @sales.last_six_months_products_sold
     when "last_year"
       @data_cantidad_de_productos_vendidos = @sales.last_year_products_sold
     else
       # default = "all_time"
       @data_cantidad_de_productos_vendidos = @sales.all_time_products_sold
     end

    @total_cantidad_de_productos_vendidos = @data_cantidad_de_productos_vendidos.values.sum


    # •  Promedio de importe por venta
    case params.dig(:promedio, :period)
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

    @data_promedio_de_importe_por_venta =
      recaudacion.merge(cantidad) do |k, recaudacion, cantidad|
        if !cantidad.zero? then
          recaudacion.fdiv(cantidad)
        else
          0
        end
    end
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
end

# Parametros de periodo
# params.dig(:recaudacion, :period)
# params.dig(:ventas, :period)
# params.dig(:productos, :period)
# params.dig(:promedio, :period)
