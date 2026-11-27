// Shared settings for the SQL. Change a window here and every feature table follows.
const LATE_ARRIVAL_DAYS = 3;   // incremental silver tables re-read this many days of bronze, so late rows land
const LABEL_DAYS = 90;         // lapsed = no order in the 90 days after the snapshot
const ACTIVE_DAYS = 365;       // the entity table holds customers who ordered in the year before the snapshot
const COMPLAINTS = ["delivery_late", "item_damaged", "refund_request"];

module.exports = { LATE_ARRIVAL_DAYS, LABEL_DAYS, ACTIVE_DAYS, COMPLAINTS };
