class Backstore::ReportsController < ApplicationController
  before_action :authorize_user
  before_action :set_sales

  helper_method :has_filters?,
                :make_message_format,
                :make_message_state,
                :make_message_state_plural,
                :make_message_seller,
                :make_message_genre,
                :group_top_genres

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
  #  (Específico de los productos!!)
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
  # • Fecha desde / hasta [*] (no es especificamente desde-hasta... ver que hacer)
  #   (como los scopes son con un range,
  #     se podría hacer un botón para custom desde-hasta y que permita elegir si agrupar by_day o by_month)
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

    @sales = @sales.genre_filter(params[:genre])
    @sales = @sales.state_filter(params[:state])
    @sales = @sales.format_filter(params[:format])
    @sales = @sales.seller_filter(params[:user_id])

    # •  Total recaudado en un período
    from, to, granularity = resolve_period(:recaudacion)
    @data_recaudacion_por_periodo  = @sales.income_in_period(from, to, granularity)
    @total_recaudacion_por_periodo = @data_recaudacion_por_periodo.values.sum

    # •  Cantidad de ventas realizadas
    from, to, granularity = resolve_period(:ventas)
    @data_cantidad_de_ventas_por_periodo = @sales.sales_count_in_period(from, to, granularity)
    @total_cantidad_de_ventas_por_periodo = @data_cantidad_de_ventas_por_periodo.values.sum

    # •  Cantidad de productos vendidos
    from, to, granularity = resolve_period(:productos)
    @data_cantidad_de_productos_vendidos = @sales.products_sold_in_period(from, to, granularity)
    @total_cantidad_de_productos_vendidos = @data_cantidad_de_productos_vendidos.values.sum

    # •  Promedio de importe por venta
    from, to, granularity = resolve_period(:promedio)
    recaudacion = @sales.income_in_period(from, to, granularity)
    cantidad = @sales.sales_count_in_period(from, to, granularity)
    @data_promedio_de_importe_por_venta = merge_sales(recaudacion, cantidad)
  end

  def analysis
    @data = { "2026-01-01" => 5, "2026-02-01" => 8, "2026-03-01" => 12, "2026-04-01" => 15, "2026-05-01" => 10, "2026-06-01" => 9 }

    #  Análisis de ventas
    #  (Específico de los productos!!)

    # • Ventas por tipo de producto (CD / Vinilo)
    from, to, granularity = resolve_period(:ventasformato)
    @data_vendidos_por_formato_pie_chart = @sales.items_sold_by_format_pie_chart(from, to)
    @data_vendidos_por_formato_line_chart =
      align_series_dates(@sales.items_sold_by_format_line_chart(from, to, granularity))
      .map { |name, data| { name: name, data: data } }
    @cantidad_CDs = @data_vendidos_por_formato_pie_chart["CD"]
    @cantidad_vinilos = @data_vendidos_por_formato_pie_chart["Vinilo"]

    # • Ventas por género musical
    #   @data_cantidad_items_vendidos_por_genero
    #   Gráfico de torta
    #   Fijo (Sin filtros generales)
    #   Se puede aplicar filtro fecha desde-hasta o por período.
    # @data_vendidos_por_genero = @sales.items_sold_by_genre
    # • Ventas por género musical
    #
    from, to, granularity = resolve_period(:productogenero)
    @data_vendidos_por_genero_pie_chart = group_top_genres(
      @sales.items_sold_by_genre_pie_chart(from, to),
      limit: 10
    )
    @top_genres = @sales.top_genres_in_period(from, to, 5)
    @data_vendidos_por_genero_line_chart =
      align_series_dates(
        @sales.items_sold_by_genre_line_chart(@top_genres, from, to, granularity)
      ).map { |name, data| { name: name, data: data } }
    @total_de_productos_vendidos = @sales.products_sold_in_period(from, to, granularity).values.sum





    # • Ventas por empleado que la efectuó
    #   @data_cantidad_items_vendidos_por_genero
    #   Gráfico de torta
    #   Con filtro según tipo(formato), estado(nuevo/usado), género
    #   Se puede aplicar filtro fecha desde-hasta o por período.
    # @data_vendidos_por_genero = @sales.items_sold_by_genre

    # • Top 5 productos más vendidos
    #   @data_top_cinco
    #   Con filtro según tipo(formato), estado(nuevo/usado), género y empleado que efectuó la venta
    #   ya está el scope scope :top_sold, ->(limit = 10) dentro de disk.rb
    #   solo es cuestión de parametrizar el limite a 5
    #   Pero...
    #   ¿Se podrá filtrar por filtros generales + filtros por períodos + filtros desde-hasta?
  end

  private

  def set_sales
    @sales = Sale.valid_sales
  end

  def authorize_user
    authorize! :read, Sale
  end

  def resolve_period(scope)
    # Params contiene la fecha en formato String: "yyyy-mm-dd"
    period = params.dig(scope, :period).presence || "all_time"

    case period
    when "last_week"
      [ 1.week.ago.midnight, Time.now, :day ]
    when "last_month"
      [ 1.month.ago.midnight, Time.now, :day ]
    when "last_three_months"
      [ 3.months.ago.midnight, Time.now, :month ]
    when "last_six_months"
      [ 6.months.ago.midnight, Time.now, :month ]
    when "last_year"
      [ 1.year.ago.midnight, Time.now, :month ]
    when "custom"
      from = parse_date(params.dig(scope, :from))
      to = parse_date(params.dig(scope, :to))
      return [ nil, nil, :month ] unless from && to && from <= to
      if (to - from).to_i > 60
        granularity = :month
      else
        granularity = :day
      end
      [ from.midnight, to.end_of_day, granularity ]
    else
      [ nil, nil, :month ] # all_time
    end
  end

  def parse_date(date)
    return nil if date.blank?
    Date.parse(date.to_s)
    rescue ArgumentError
      nil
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

# Fechas donde no hay ninguna venta se ponen como { fecha => 0 }
# Fechas donde no hay ventas para un parámetro pero para otro sí se alinean.
def align_series_dates(data)
  all_dates = data.values.flat_map(&:keys).uniq.sort
  data.each do |format, series|
    data[format] = all_dates.each_with_object({}) { |d, h| h[d] = series[d] || 0 }
  end
  data
end

# Agrupa un hash { label => count } en top (limit-1) + "Otros".
def group_top_genres(hash, limit: 10)
  return hash if hash.size <= limit
  sorted = hash.sort_by { |_, v| -v }
  top = sorted.first(limit - 1).to_h
  rest = sorted[(limit - 1)..].sum { |_, v| v }
  top["Otros"] = rest if rest > 0
  top
end

end
