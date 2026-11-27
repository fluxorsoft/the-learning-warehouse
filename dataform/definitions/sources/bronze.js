// The bronze tables, loaded by data/load_bronze.py (in a real platform: Datastream, a Pub/Sub BigQuery
// subscription, Kafka Connect and dlt). Dataform reads them; it never writes bronze.
const tables = {
  cdc_customers: "Datastream (append-only) from the customers table in Cloud SQL: one row per change",
  events_web: "Pub/Sub BigQuery subscription on the web-events topic: one row per message",
  kafka_orders: "Kafka Connect BigQuery sink on topic retail.orders: one row per record",
  api_support_tickets: "dlt from the helpdesk API: one row per ticket version per load",
};
for (const [name, description] of Object.entries(tables)) {
  declare({ schema: "gift_bronze", name, description });
}
