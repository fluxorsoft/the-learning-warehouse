-- Chapter 10: the fix. Tell the model what happened on the same day last year, so it knows a peak is coming.
-- ARIMA_PLUS_XREG takes extra columns ("regressors") whose future values are known: last year's units are.
CREATE OR REPLACE TABLE gift_ml.daily_units_xreg AS
SELECT d.category, d.day, d.units, ly.units AS units_last_year
FROM gift_ml.daily_units d
JOIN gift_ml.daily_units ly ON ly.category = d.category AND ly.day = DATE_SUB(d.day, INTERVAL 364 DAY);

CREATE OR REPLACE MODEL gift_ml.demand_forecast_xreg
OPTIONS (model_type = 'ARIMA_PLUS_XREG', time_series_timestamp_col = 'day', time_series_data_col = 'units',
         time_series_id_col = 'category', horizon = 30, holiday_region = 'GB') AS
SELECT category, day, units, units_last_year FROM gift_ml.daily_units_xreg WHERE day <= '2026-10-14';

SELECT f.category,
       ROUND(SUM(f.forecast_value)) AS forecast_units,
       SUM(a.units) AS actual_units,
       ROUND(100 * (SUM(f.forecast_value) - SUM(a.units)) / SUM(a.units), 1) AS percent_off,
       ROUND(100 * AVG(ABS(f.forecast_value - a.units) / NULLIF(a.units, 0)), 1) AS mean_daily_percent_error,
       ROUND(100 * COUNTIF(a.units BETWEEN f.prediction_interval_lower_bound AND f.prediction_interval_upper_bound) / COUNT(*)) AS percent_days_inside_interval
FROM ML.FORECAST(MODEL gift_ml.demand_forecast_xreg, STRUCT(30 AS horizon, 0.9 AS confidence_level),
       (SELECT category, day, units_last_year FROM gift_ml.daily_units_xreg WHERE day > '2026-10-14')) f
JOIN gift_ml.daily_units a ON a.category = f.category AND a.day = DATE(f.forecast_timestamp)
GROUP BY f.category ORDER BY actual_units DESC;
