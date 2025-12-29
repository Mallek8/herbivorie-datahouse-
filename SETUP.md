# Setup Guide

## Quick Start

### Prerequisites

- PostgreSQL 15 or higher
- Database user with `CREATE SCHEMA` and `CREATE FUNCTION` privileges
- `psql` command-line tool

### Step-by-Step Installation

1. **Create the database:**
   ```sql
   CREATE DATABASE herbivorie_db
     WITH ENCODING 'UTF8'
          LC_COLLATE='en_US.UTF-8'
          LC_CTYPE='en_US.UTF-8';
   ```

2. **Execute core schemas (in order):**
   ```bash
   psql -d herbivorie_db -f core/01_schema_herbivorie.sql
   psql -d herbivorie_db -f staging/10_schema_carnet.sql
   psql -d herbivorie_db -f meteo/20_schema_meteo.sql
   ```

3. **Set up interfaces:**
   ```bash
   psql -d herbivorie_db -f emir/30_emir_lecture.sql
   psql -d herbivorie_db -f emir/31_emir_ecriture.sql
   ```

4. **Create data warehouse:**
   ```bash
   psql -d herbivorie_db -f dwh/40_schema_dwh.sql
   psql -d herbivorie_db -f dwh/41_dwh_load.sql
   psql -d herbivorie_db -f dwh/42_dwh_views.sql
   ```

5. **Add performance indexes:**
   ```bash
   psql -d herbivorie_db -f optimisation/50_performance_indexes.sql
   ```

6. **Configure access control (IMPORTANT):**
   
   **Before running the access control script**, you must customize it:
   
   - Open `access_control/Herbivorie_access_control.sql`
   - Replace all instances of `ige487_XX` with your actual role names
   - Replace `ige487_69db` with your database name
   - Update the role arrays to match your environment
   
   Then execute:
   ```bash
   psql -d herbivorie_db -f access_control/Herbivorie_access_control.sql
   ```

## Loading Data

### 1. Prepare Temporary Schema

```bash
psql -d herbivorie_db -f external_data/00_create_temp_schema.sql
```

### 2. Load CSV Files

```bash
# Example for team 63
\copy Herbivorie_Temp.temp_placette_63 FROM 'data/team63/placettes.csv' CSV HEADER;
\copy Herbivorie_Temp.temp_plant_obs_63 FROM 'data/team63/plants.csv' CSV HEADER;
\copy Herbivorie_Temp.temp_meteo_63 FROM 'data/team63/meteo.csv' CSV HEADER;
```

### 3. Transform and Integrate

```bash
# Choose the appropriate integration script
psql -d herbivorie_db -f external_data/integrate_team_63.sql
# OR
psql -d herbivorie_db -f external_data/integrate_team_65.sql
# OR
psql -d herbivorie_db -f external_data/integrate_team_68.sql
```

### 4. Execute ELT

```bash
psql -d herbivorie_db -f elt/30_elt_global.sql
```

Or call the procedure directly:
```sql
CALL ELT_Global();
```

### 5. Load Data Warehouse

```sql
CALL Herbivorie_DWH.Load_DWH();
```

## Verification

Run test scripts to verify installation:

```bash
# Performance tests
psql -d herbivorie_db -f tests/01_test_performance.sql

# Index analysis
psql -d herbivorie_db -f tests/02_test_cout_index.sql

# DWH verification
psql -d herbivorie_db -f dwh/test_dwh_queries.sql
```

## Troubleshooting

### Common Issues

1. **Schema already exists errors:**
   - Some scripts use `DROP SCHEMA IF EXISTS CASCADE` - this is intentional
   - If you need to preserve data, comment out DROP statements

2. **Role not found errors:**
   - Update `access_control/Herbivorie_access_control.sql` with your actual roles
   - Or skip the access control script if not needed for your use case

3. **Foreign key constraint violations:**
   - Ensure scripts are run in the correct order
   - Check that reference data (sites, zones, etc.) exists before loading dependent data

4. **Domain constraint violations:**
   - Check data format matches domain definitions
   - Review rejection logs in `Herbivorie_Staging.Rejets`

## Customization

### Database Name
Replace `herbivorie_db` with your preferred database name throughout the scripts, or use environment variables.

### Role Names
Update role names in:
- `access_control/Herbivorie_access_control.sql`

### Site Names
Default site is 'MV' (Mont Veyrie). Modify in `elt/30_elt_global.sql` if needed.

## Next Steps

- Review the README.md for usage examples
- Explore the analytical queries in `dwh/test_dwh_queries.sql`
- Check common queries in `queries/common_queries.sql`

