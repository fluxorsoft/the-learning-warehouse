-- Chapter 10: train on everything up to 14 October 2026, forecast the next 30 days, and compare with what happened.
CREATE OR REPLACE MODEL gift_ml.demand_forecast
OPTIONS (
  model_type = 'ARIMA_PLUS',
  time_series_timestamp_col = 'day',
  time_series_data_col = 'units',
  time_series_id_col = 'category',     -- one model per category, trained together
  horizon = 30,
  holiday_region = 'GB'                -- UK bank holidays and Christmas
) AS
SELECT category, day, units FROM gift_ml.daily_units WHERE day <= '2026-10-14';

-- Forecast against what really sold, per category, over the 30 days
SELECT f.category,
       ROUND(SUM(f.forecast_value)) AS forecast_units,
       SUM(a.units) AS actual_units,
       ROUND(100 * (SUM(f.forecast_value) - SUM(a.units)) / SUM(a.units), 1) AS percent_off,
       ROUND(100 * AVG(ABS(f.forecast_value - a.units) / NULLIF(a.units, 0)), 1) AS mean_daily_percent_error,
       ROUND(100 * COUNTIF(a.units BETWEEN f.prediction_interval_lower_bound AND f.prediction_interval_upper_bound) / COUNT(*)) AS percent_days_inside_interval
FROM ML.FORECAST(MODEL gift_ml.demand_forecast, STRUCT(30 AS horizon, 0.9 AS confidence_level)) f
JOIN gift_ml.daily_units a ON a.category = f.category AND a.day = DATE(f.forecast_timestamp)
GROUP BY f.category ORDER BY actual_units DESC;
