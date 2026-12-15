-- mysql command-line client only, launched from the repository root.
-- Run in batch mode without --force so any error stops the setup.
SOURCE sql/01_database_schema.sql
SOURCE sql/02_data_import.sql
SOURCE sql/03_data_cleaning.sql
SOURCE sql/07_views.sql
SOURCE sql/08_stored_procedures.sql
SOURCE tests/validation.sql
