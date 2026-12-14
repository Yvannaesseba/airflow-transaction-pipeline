# Airflow Transaction Pipeline

An automated pipeline that generates synthetic financial transactions every 5 minutes, loads them into MySQL and checks the expected row count for each batch. It runs in Docker, with Apache Airflow for orchestration, email notifications on success, and Grafana for monitoring data freshness.

## Why I built this

<!-- 2–3 sentences in your own words: what you wanted to learn, and why it matters to you. -->

## What it does

Every 5 minutes, an Apache Airflow DAG runs three tasks:

1. **generate_data** – creates 500 synthetic transactions with Faker and writes them to a CSV, labelled with a batch ID.
2. **load_to_mysql** – deletes any rows with that batch ID, then inserts the new rows, all in one database transaction. Re-running a batch replaces it rather than duplicating it, and a failed load leaves nothing half-written.
3. **verify_load** – counts the rows for the batch in MySQL and fails the run if the count does not match the number loaded.

When `verify_load` succeeds, Airflow sends an email with the batch ID and row count. Grafana sends an alert if no new batch arrives for 15 minutes.

## Architecture

```mermaid
%%{init: {'theme': 'neutral'}}%%
flowchart TD
    subgraph Docker["Docker Compose"]
        subgraph Airflow["Apache Airflow · Every 5 minutes"]
            GEN["generate_data<br/>Generate 500 transactions"]
            LOAD["load_to_mysql<br/>Delete batch, insert, commit"]
            VER["verify_load<br/>Validate row count"]
            GEN -->|then| LOAD -->|then| VER
        end

        GEN --> CSV[("CSV files")]
        CSV --> LOAD

        LOAD --> DB[("MySQL<br/>Financial transactions")]
        VER -. Verify count .-> DB

        Airflow -. Metadata .-> PG[("PostgreSQL<br/>Airflow metadata")]

        DB -->|Query metrics| GRAF["Grafana"]
        PMA["phpMyAdmin"] -->|Browse data| DB
    end

    VER -->|Success| MAIL1["Email: Batch loaded"]
    GRAF -->|No new batch for 15 min| MAIL2["Email: Freshness alert"]
```

## Tech stack

Python 3.11 · Apache Airflow 2.10.5 · MySQL 8.0 · PostgreSQL 15 (Airflow metadata) · Docker Compose · Grafana 11.3 · phpMyAdmin · Faker · PyMySQL

## Project structure

```
├── dags/financial_pipeline_dag.py              # The pipeline: tasks, schedule, email callback
├── include/generator.py                        # Synthetic transaction generator
├── sql/exploration_queries.sql                 # Queries used to check and explore the data
├── grafana/financial_pipeline_dashboard.json   # Exported Grafana dashboard
├── data/                                       # Generated CSVs (not committed)
├── docker-compose.yml                          # All services
├── Dockerfile                                  # Airflow image with extra Python libraries
├── requirements.txt
├── .env.example                                # Settings template (copy to .env)
└── .gitignore
```

## How to run it

Requirements: Docker Desktop with at least 4 GB of memory.

```bash
cp .env.example .env      
docker compose build
docker compose up airflow-init
docker compose up -d
```

| Service                   | Address               |
| ------------------------- | --------------------- |
| Airflow                   | http://localhost:8080 |
| phpMyAdmin                | http://localhost:8081 |
| Grafana                   | http://localhost:3000 |
| MySQL (from your machine) | localhost:3307        |

**Email:** set the `AIRFLOW__SMTP__...` variables and `ALERT_EMAIL` in `.env`. For Gmail, use an App Password, not your account password.

**Grafana:** add MySQL as a data source (host `mysql:3306`), import the dashboard from `grafana/`, then create an alert rule on "minutes since last batch" above 15.

**Stopping:** `docker compose down` stops everything and keeps the data. `docker compose down -v` also deletes all data and Airflow history.

## Results

- Ran unattended for 103 consecutive batches: 51,500 rows, every batch holding 500 rows.
- Status shares came out at 91.8% completed, 5.1% pending and 3.1% failed, against a target of 92 / 5 / 3.
- The success email and the Grafana freshness alert were both tested: the alert fired when the DAG was paused and resolved when it resumed.

## Findings and limitations

- **Account IDs are random per transaction.** In a later check of about 53,500 rows, the busiest account had only 4 transactions, so account-level analysis is not meaningful. Next step: a fixed set of accounts.
- **Amounts depend on transaction type, not currency.** A 50,000 deposit is generated the same way in NGN, USD or ZAR. Amounts should never be summed across currencies.
- **Credentials are in `.env`.** In production they would be stored in Airflow Connections or a secrets manager.
- **The Grafana alert rule is created by hand** and is not yet stored in the repository.
- **No automated tests yet.**

## Credits

Built during the Amdari Data & Cloud Engineering internship, as a guided and supervised project.
