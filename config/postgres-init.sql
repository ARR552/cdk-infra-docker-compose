-- ProverDB
\connect master master_user;
CREATE USER prover_user with password 'redacted';
CREATE DATABASE prover_db OWNER prover_user;
\connect prover_db prover_user;
CREATE SCHEMA state;
CREATE TABLE state.nodes (hash BYTEA PRIMARY KEY, data BYTEA NOT NULL);
CREATE TABLE state.program (hash BYTEA PRIMARY KEY, data BYTEA NOT NULL);
grant all privileges on database prover_db to prover_user;

-- CREATE DATABASE prover_db;
-- \connect prover_db;

-- CREATE SCHEMA state;

-- CREATE TABLE state.nodes (hash BYTEA PRIMARY KEY, data BYTEA NOT NULL);
-- CREATE TABLE state.program (hash BYTEA PRIMARY KEY, data BYTEA NOT NULL);

-- CREATE USER prover_user with password 'redacted';
-- ALTER DATABASE prover_db OWNER TO prover_user;
-- ALTER SCHEMA state OWNER TO prover_user;
-- ALTER SCHEMA public OWNER TO prover_user;
-- ALTER TABLE state.nodes OWNER TO prover_user;
-- ALTER TABLE state.program OWNER TO prover_user;
-- ALTER USER prover_user SET SEARCH_PATH=state;
-- grant all privileges on database prover_db to prover_user;


-- {{range .dbs}}
--     \connect {{$.master_db}} {{$.master_user}};
--     CREATE USER {{.user}} with password '{{.password}}';
--     CREATE DATABASE {{.name}} OWNER {{.user}};
--     {{if .init}}
--         \connect {{.name}} {{.user}};
--         {{.init}}
--     {{end}}
--     grant all privileges on database {{.name}} to {{.user}};
-- {{end}}

-- EventDB
\connect master master_user;
CREATE USER event_user with password 'redacted';
CREATE DATABASE event_db OWNER event_user;
\connect event_db event_user;
CREATE TYPE level_t AS ENUM ('emerg', 'alert', 'crit', 'err', 'warning', 'notice', 'info', 'debug');
CREATE TABLE public.event (
   id BIGSERIAL PRIMARY KEY,
   received_at timestamp WITH TIME ZONE default CURRENT_TIMESTAMP,
   ip_address inet,
   source varchar(32) not null,
   component varchar(32),
   level level_t not null,
   event_id varchar(32) not null,
   description text,
   data bytea,
   json jsonb
);
grant all privileges on database event_db to event_user;

-- PoolDB
\connect master master_user;
CREATE USER pool_user with password 'redacted';
CREATE DATABASE pool_db OWNER pool_user;
grant all privileges on database pool_db to pool_user;

-- StateDB
\connect master master_user;
CREATE USER state_user with password 'redacted';
CREATE DATABASE state_db OWNER state_user;
grant all privileges on database state_db to state_user;

-- AggregatorDB
\connect master master_user;
CREATE USER aggregator_user with password 'redacted';
CREATE DATABASE aggregator_db OWNER aggregator_user;
grant all privileges on database aggregator_db to aggregator_user;

-- AggregatorSyncerDB
\connect master master_user;
CREATE USER aggregator_syncer_db_user with password 'redacted';
CREATE DATABASE aggregator_syncer_db OWNER aggregator_syncer_db_user;
grant all privileges on database aggregator_syncer_db to aggregator_syncer_db_user;

-- BridgeDB
\connect master master_user;
CREATE USER bridge_user with password 'redacted';
CREATE DATABASE bridge_db OWNER bridge_user;
grant all privileges on database bridge_db to bridge_user;

-- DACDB
\connect master master_user;
CREATE USER dac_user with password 'redacted';
CREATE DATABASE dac_db OWNER dac_user;
grant all privileges on database dac_db to dac_user;

-- PoolManagerDB
\connect master master_user;
CREATE USER pool_manager_user with password 'redacted';
CREATE DATABASE pool_manager_db OWNER pool_manager_user;
grant all privileges on database pool_manager_db to pool_manager_user;

-- OPSuccinctDB
\connect master master_user;
CREATE USER op_succinct_user with password 'op_succinct_password';
CREATE DATABASE op_succinct_db OWNER op_succinct_user;
grant all privileges on database op_succinct_db to op_succinct_user;
