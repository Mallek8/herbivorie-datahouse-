# Herbivorie Database System

[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-15+-336791.svg?logo=postgresql&logoColor=white)](https://www.postgresql.org/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

A production-ready PostgreSQL database system for ecological research data management. This system provides a complete solution for integrating multi-site observational data with meteorological data through an enterprise-grade ELT pipeline and dimensional data warehouse.

## Overview

The Herbivorie Database System is designed to manage complex ecological research data, specifically for studying plant species migration and climate change impacts. It implements industry-standard database patterns including normalized operational schemas, staging areas, data validation, and a star-schema data warehouse for analytical workloads.

### Key Features

- **Multi-Site Data Integration**: Seamlessly integrates heterogeneous data from multiple external sources
- **Enterprise ELT Pipeline**: Complete Extract-Load-Transform workflow with validation and error handling
- **Dimensional Data Warehouse**: Star schema design optimized for analytical queries
- **Role-Based Security**: Granular access control with secure function-based interfaces
- **Temporal Data Management**: Historical tracking of plant locations and observations
- **Meteorological Integration**: Comprehensive weather data management and analysis

## Architecture

The system employs a multi-schema architecture following data warehouse best practices:

```
┌─────────────────────────────────────────────────────────────┐
│                    External Data Sources                     │
│              (CSV files from multiple teams)                │
└──────────────────────┬──────────────────────────────────────┘
                       │
                       ▼
┌─────────────────────────────────────────────────────────────┐
│         Herbivorie_Temp (Landing Zone)                      │
│    Raw data import, no constraints, error-tolerant          │
└──────────────────────┬──────────────────────────────────────┘
                       │
                       ▼
┌─────────────────────────────────────────────────────────────┐
│      Herbivorie_Staging (Validation & Transformation)       │
│    Standardized format, domain validation, data cleaning    │
└──────────────────────┬──────────────────────────────────────┘
                       │
                       ▼
┌─────────────────────────────────────────────────────────────┐
│         Herbivorie (Operational Database)                    │
│    5NF normalized, transactional, referential integrity      │
└───────┬───────────────────────────────────────┬─────────────┘
        │                                       │
        ▼                                       ▼
┌──────────────────────┐          ┌──────────────────────────┐
│  Herbivorie_DWH      │          │  Herbivorie_METEO         │
│  (Data Warehouse)    │          │  (Meteorological Data)    │
│  Star schema         │          │  Weather observations     │
│  Analytical views    │          │  Climate data             │
└──────────────────────┘          └──────────────────────────┘
```

### Schema Components

1. **`Herbivorie`** - Core operational database
   - Normalized tables (5NF)
   - Spatial hierarchy: Site → Zone → Placette → Parcelle
   - Plant lifecycle management with temporal tracking
   - Observation types: dimensions, health states, flowering events
   - Reference catalogs: trees, stands, states, rates

2. **`Herbivorie_Staging`** - Data validation layer
   - Standardized carnet tables (Placette, Plant, Observations, Meteo)
   - Domain-based validation functions
   - ELT procedures with rejection tracking
   - Data transformation and cleaning

3. **`Herbivorie_DWH`** - Analytical data warehouse
   - Star schema with surrogate keys
   - Dimensions: date, site, plant, observation_type, meteo
   - Fact tables: observations, flowering, meteorological
   - Pre-built analytical views

4. **`Herbivorie_METEO`** - Meteorological data
   - Temperature, humidity, wind, pressure, precipitation
   - Daily aggregation and validation
   - Climate analysis support

5. **`Herbivorie_EMIR_Lecture`** - Secure read interface
   - Function-based access (SECURITY DEFINER)
   - Read-only operations for external consumers
   - Query functions for common use cases

6. **`Herbivorie_EMIR_Ecriture`** - Secure write interface
   - Controlled data modification procedures
   - Validation and audit capabilities

## Prerequisites

- **PostgreSQL 15+** (tested with PostgreSQL 15.0+)
- Database with UTF-8 encoding
- User with `CREATE SCHEMA` and `CREATE FUNCTION` privileges
- `psql` command-line tool or compatible SQL client

## Installation

### 1. Create Database

```sql
CREATE DATABASE herbivorie_db
  WITH ENCODING 'UTF8'
       LC_COLLATE='en_US.UTF-8'
       LC_CTYPE='en_US.UTF-8';
```

### 2. Execute Schema Scripts

Execute scripts in the following order:

```bash
# Core operational schema
psql -d herbivorie_db -f core/01_schema_herbivorie.sql

# Staging schema and ELT procedures
psql -d herbivorie_db -f staging/10_schema_carnet.sql

# Meteorological schema
psql -d herbivorie_db -f meteo/20_schema_meteo.sql

# EMIR interfaces (read/write)
psql -d herbivorie_db -f emir/30_emir_lecture.sql
psql -d herbivorie_db -f emir/31_emir_ecriture.sql

# Data warehouse
psql -d herbivorie_db -f dwh/40_schema_dwh.sql
psql -d herbivorie_db -f dwh/41_dwh_load.sql
psql -d herbivorie_db -f dwh/42_dwh_views.sql

# Performance optimization indexes
psql -d herbivorie_db -f optimisation/50_performance_indexes.sql
```

### 3. Configure Access Control

**Note**: The access control script (`access_control/Herbivorie_access_control.sql`) contains hardcoded role names. Update the role names to match your environment before execution:

```sql
-- Update these role names in the script:
-- Replace 'ige487_XX' with your actual role names
```

Then execute:
```bash
psql -d herbivorie_db -f access_control/Herbivorie_access_control.sql
```

## Data Integration

### Loading External Data

The system supports integration of data from multiple external sources with different formats.

#### Example: Integrating Team Data

```bash
# 1. Create temporary schema
psql -d herbivorie_db -f external_data/00_create_temp_schema.sql

# 2. Load CSV files into temporary tables
\copy Herbivorie_Temp.temp_placette_63 FROM 'data/team63/placettes.csv' CSV HEADER;
\copy Herbivorie_Temp.temp_plant_obs_63 FROM 'data/team63/plants.csv' CSV HEADER;
\copy Herbivorie_Temp.temp_meteo_63 FROM 'data/team63/meteo.csv' CSV HEADER;

# 3. Transform and integrate (example for team 63)
psql -d herbivorie_db -f external_data/integrate_team_63.sql

# 4. Execute global ELT to load into operational database
psql -d herbivorie_db -f elt/30_elt_global.sql
```

### ELT Process

The ELT (Extract-Load-Transform) process validates and loads data:

1. **Placette_ELT()**: Validates and loads plot data, creates sites/zones if missing
2. **Plant_ELT()**: Creates/updates plants and their temporal locations
3. **Observations_ELT()**: Loads dimension measurements, health states, and flowering events
4. **Meteo_ELT()**: Aggregates and loads meteorological data

Rejected records are logged in `Herbivorie_Staging.Rejets` for review.

### Loading Data Warehouse

After operational data is loaded:

```sql
CALL Herbivorie_DWH.Load_DWH();
```

This procedure:
- Populates dimension tables (idempotent with `ON CONFLICT DO NOTHING`)
- Loads fact tables (truncates and reloads for consistency)
- Reports row counts for verification

## Project Structure

```
.
├── core/                          # Core operational schema
│   └── 01_schema_herbivorie.sql   # Main database schema (5NF)
├── staging/                       # Staging and validation
│   └── 10_schema_carnet.sql      # Staging tables and ELT procedures
├── elt/                          # ELT orchestration
│   └── 30_elt_global.sql         # Master ELT procedure
├── meteo/                        # Meteorological schema
│   └── 20_schema_meteo.sql       # Weather data tables
├── dwh/                          # Data warehouse
│   ├── 40_schema_dwh.sql         # Star schema definition
│   ├── 41_dwh_load.sql           # DWH loading procedure
│   ├── 42_dwh_views.sql          # Analytical views
│   └── test_dwh_queries.sql      # Sample analytical queries
├── access_control/               # Security configuration
│   └── Herbivorie_access_control.sql  # Role-based access setup
├── external_data/                 # External data integration
│   ├── 00_create_temp_schema.sql # Temporary landing schema
│   ├── integrate_team_63.sql     # Team 63 integration script
│   ├── integrate_team_65.sql     # Team 65 integration script
│   └── integrate_team_68.sql     # Team 68 integration script
├── emir/                         # Secure interfaces
│   ├── 30_emir_lecture.sql       # Read-only interface functions
│   └── 31_emir_ecriture.sql      # Write interface procedures
├── optimisation/                # Performance tuning
│   └── 50_performance_indexes.sql # Index definitions
├── tests/                        # Test scripts
│   ├── 01_test_performance.sql   # Performance benchmarks
│   └── 02_test_cout_index.sql    # Index cost analysis
└── queries/                      # Common queries
    └── common_queries.sql        # Frequently used queries
```

## Data Model

### Spatial Hierarchy

```
Site
  └── Zone
      └── Placette
          └── Parcelle
```

### Plant Data Model

- **Plant**: Unique identifier (format: `MM[A-C][0-9]{4}`)
- **Localisation**: Temporal tracking of plant positions
- **ObsDimension**: Growth measurements (length, width)
- **ObsEtat**: Health status tracking
- **ObsFloraison**: Flowering events

### Observation Types

- **Dimensions**: Leaf measurements (length_mm, width_mm)
- **States**: Health codes (O=OK, B=Bad, X=Dead, etc.)
- **Flowering**: Single flowering event per plant

### Meteorological Data

- Temperature (min/max daily)
- Humidity (min/max daily)
- Wind speed (min/max daily)
- Atmospheric pressure (min/max daily)
- Precipitation (total, natural)

## Security & Access Control

The system implements role-based access control (RBAC):

- **Developer Role**: Full access (SELECT, INSERT, UPDATE, DELETE) on operational schemas
- **ELT Role**: Privileges for staging operations and ELT execution
- **Analyst Role**: Read-only access to data warehouse and analytical views
- **External Consumer Roles**: Read-only access via secure EMIR functions

All access to operational tables is restricted. External consumers access data exclusively through functions in `Herbivorie_EMIR_Lecture` schema using `SECURITY DEFINER` for controlled access.

## Usage Examples

### Query Plants by Location

```sql
SELECT * FROM Herbivorie_EMIR_Lecture.Rechercher_Plants('MV', 'ZONE1');
```

### Get Plant History

```sql
SELECT * FROM Herbivorie_EMIR_Lecture.Historique_Plant('MMA0001');
```

### Analytical Query (Data Warehouse)

```sql
-- Observations by site and month
SELECT 
  ds.site_code,
  dd.annee,
  dd.mois,
  COUNT(*) as nb_observations,
  AVG(fo.longueur_mm) as avg_length_mm,
  AVG(fo.largeur_mm) as avg_width_mm
FROM Herbivorie_DWH.fait_observation fo
JOIN Herbivorie_DWH.dim_site ds ON fo.site_key = ds.site_id
JOIN Herbivorie_DWH.dim_date dd ON fo.date_key = dd.date_id
GROUP BY ds.site_code, dd.annee, dd.mois
ORDER BY ds.site_code, dd.annee, dd.mois;
```

### Cross-Analysis: Weather vs. Plant Growth

```sql
-- Correlation between temperature and plant growth
SELECT 
  ds.site_code,
  dd.saison,
  AVG(fm.temp_max) as avg_max_temp,
  AVG(fo.longueur_mm) as avg_leaf_length,
  COUNT(DISTINCT fo.plant_key) as plants_observed
FROM Herbivorie_DWH.fait_observation fo
JOIN Herbivorie_DWH.dim_site ds ON fo.site_key = ds.site_id
JOIN Herbivorie_DWH.dim_date dd ON fo.date_key = dd.date_id
JOIN Herbivorie_DWH.fait_meteo_jour fm ON dd.date_id = fm.date_key
GROUP BY ds.site_code, dd.saison
ORDER BY ds.site_code, dd.saison;
```

## Testing

Run test scripts to verify installation and performance:

```bash
# Performance tests
psql -d herbivorie_db -f tests/01_test_performance.sql

# Index cost analysis
psql -d herbivorie_db -f tests/02_test_cout_index.sql

# Data warehouse verification
psql -d herbivorie_db -f dwh/test_dwh_queries.sql
```

## Performance Optimization

The system includes strategic indexes for optimal query performance:

- Primary key indexes (automatic)
- Foreign key indexes
- Composite indexes for common join patterns
- Indexes on temporal columns for date range queries
- Partial indexes for filtered queries

See `optimisation/50_performance_indexes.sql` for complete index definitions.

## Database Design Principles

- **5NF Normalization**: Properly decomposed tables to eliminate redundancy
- **Domain Constraints**: Business rules enforced at database level using custom domains
- **Temporal Tracking**: Historical data management for plant locations
- **Referential Integrity**: Complete foreign key relationships
- **Data Validation**: Multi-layer validation (staging → operational)
- **Idempotent Operations**: Safe to re-run ELT and DWH loading procedures

## Contributing

Contributions are welcome! Please:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Authors

- **Hannachi Mallek** 
- **Mamady III Diakite** 

## Acknowledgments

- PostgreSQL community for excellent documentation and tools
- Contributors and testers who provided feedback

---

**Built with PostgreSQL 15+ | Enterprise Database Architecture**

