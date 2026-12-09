-- ============================================================================
-- core_schema.sql -- the I-SPI core schema: projects and access keys, the raw
-- assay tables (xmap_*), annotations, the curve registry (curve_lookup), source
-- aliases, the settings-cascade functions, the *_for_fit views and their
-- triggers and sequences. Loaded BEFORE calib_schema.sql (which references
-- curve_lookup and xmap_header).
--
-- Source: started from i-spi-deployment/db/10_ispi_core.sql (a schema-only
-- pg_dump of the production database, plus 15_fresh_install.sql), then made
-- IDEMPOTENT and hand-maintained here (design note decisions 45 and 47). From
-- now on THIS file is the source: change it, test it, release it.
--
-- Differences from production, all deliberate:
--   * curve_lookup_real_project_chk is project_id > 0 (a new database numbers
--     its projects from 1); production has project_id >= 16 (decision 50).
--   * Retired objects (decisions 46, 49 and 51) are not created.
--
-- Idempotent: CREATE ... IF NOT EXISTS, CREATE OR REPLACE for functions and
-- views, constraints and the identity column guarded by a catalogue check,
-- triggers dropped and recreated. Safe to load twice on an empty database.
-- It is a snapshot for NEW databases; an existing database reaches it through
-- the generated migration, never by loading this file.
-- ============================================================================

CREATE SCHEMA IF NOT EXISTS madi_lumi_users;
CREATE SCHEMA IF NOT EXISTS madi_results;

-- Function bodies are not validated at creation (they name tables created later).
SET check_function_bodies = false;

--
-- Name: calib_settings_candidates(integer, character varying, character varying, character varying, character varying); Type: FUNCTION; Schema: madi_results; Owner: -
--

CREATE OR REPLACE FUNCTION madi_results.calib_settings_candidates(p_project integer, p_study character varying, p_experiment character varying, p_feature character varying, p_antigen character varying) RETURNS TABLE(param_name text, param_data_type text, param_integer_value integer, param_numeric_value numeric, param_boolean_value boolean, param_character_value text, tier_rank integer)
    LANGUAGE sql STABLE
    AS $$
  SELECT s.param_name, s.param_data_type,
         s.param_integer_value, s.param_numeric_value,
         s.param_boolean_value, s.param_character_value,
         -- rank by how specific the matched tier is (5 = full key ... 0 = system)
         CASE
           WHEN s.project_id <> -1 AND s.study_accession <> '__none__'
             AND s.experiment_accession <> '__none__' AND s.feature <> '__none__'
             AND s.antigen <> '__none__'                                   THEN 5
           WHEN s.project_id <> -1 AND s.study_accession <> '__none__'
             AND s.experiment_accession <> '__none__' AND s.feature <> '__none__' THEN 4
           WHEN s.project_id <> -1 AND s.study_accession <> '__none__'
             AND s.experiment_accession <> '__none__'                      THEN 3
           WHEN s.project_id <> -1 AND s.study_accession <> '__none__'     THEN 2
           WHEN s.project_id <> -1                                         THEN 1
           ELSE 0   -- __system__
         END AS tier_rank
    FROM madi_results.calib_settings s
   WHERE (s.project_id           = p_project    OR s.project_id           = -1)
     AND (s.study_accession      = p_study      OR s.study_accession      = '__none__')
     AND (s.experiment_accession = p_experiment OR s.experiment_accession = '__none__')
     AND (s.feature              = p_feature    OR s.feature              = '__none__')
     AND (s.antigen              = p_antigen    OR s.antigen              = '__none__')
$$;


--
-- Name: madi_multiplate_group_id(integer, text, text, text, text, text, text, text); Type: FUNCTION; Schema: madi_results; Owner: -
--

CREATE OR REPLACE FUNCTION madi_results.madi_multiplate_group_id(p_project_id integer, p_study text, p_experiment text, p_nominal text, p_source text, p_wavelength text, p_antigen text, p_feature text) RETURNS uuid
    LANGUAGE sql IMMUTABLE
    AS $$
  SELECT md5(
    array_to_string(ARRAY[
      COALESCE(p_project_id::text, '__none__'),
      COALESCE(p_study,            '__none__'),
      COALESCE(p_experiment,       '__none__'),
      COALESCE(p_nominal,          '__none__'),
      COALESCE(p_source,           '__none__'),
      COALESCE(p_wavelength,       '__none__'),
      COALESCE(p_antigen,          '__none__'),
      COALESCE(p_feature,          '__none__')
    ], '|')            -- '|' separator so adjacent fields cannot run together
  )::uuid
$$;


--
-- Name: resolve_settings(integer, character varying, character varying, character varying, character varying); Type: FUNCTION; Schema: madi_results; Owner: -
--

CREATE OR REPLACE FUNCTION madi_results.resolve_settings(p_project integer, p_study character varying, p_experiment character varying, p_feature character varying, p_antigen character varying) RETURNS TABLE(param_name text, param_data_type text, value_text text, tier_rank integer)
    LANGUAGE sql STABLE
    AS $$
  SELECT DISTINCT ON (c.param_name)
         c.param_name, c.param_data_type,
         CASE c.param_data_type
           WHEN 'integer'   THEN c.param_integer_value::text
           WHEN 'numeric'   THEN c.param_numeric_value::text
           WHEN 'boolean'   THEN c.param_boolean_value::text
           WHEN 'character' THEN c.param_character_value
         END AS value_text,
         c.tier_rank
    FROM madi_results.calib_settings_candidates(
           p_project, p_study, p_experiment, p_feature, p_antigen) c
   ORDER BY c.param_name, c.tier_rank DESC
$$;


--
-- Name: resolve_settings_batch(bigint[]); Type: FUNCTION; Schema: madi_results; Owner: -
--

CREATE OR REPLACE FUNCTION madi_results.resolve_settings_batch(p_curve_ids bigint[]) RETURNS TABLE(curve_id bigint, param_name text, param_data_type text, value_text text, tier_rank integer)
    LANGUAGE sql STABLE
    AS $$
  SELECT cl.curve_id, r.param_name, r.param_data_type, r.value_text, r.tier_rank
    FROM madi_results.curve_lookup cl
    CROSS JOIN LATERAL madi_results.resolve_settings(
        COALESCE(cl.project_id, -1),
        COALESCE(cl.study_accession, '__none__'),
        COALESCE(cl.experiment_accession, '__none__'),
        COALESCE(cl.feature, '__none__'),
        COALESCE(cl.antigen, '__none__')) r
   WHERE cl.curve_id = ANY(p_curve_ids)
$$;


--
-- Name: trg_set_multiplate_group_id(); Type: FUNCTION; Schema: madi_results; Owner: -
--

CREATE OR REPLACE FUNCTION madi_results.trg_set_multiplate_group_id() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.multiplate_group_id := madi_results.madi_multiplate_group_id(
        NEW.project_id,
        NEW.study_accession,
        NEW.experiment_accession,
        NEW.nominal_sample_dilution,
        NEW.source,
        NEW.wavelength,
        NEW.antigen,
        NEW.feature
    );
    RETURN NEW;
END;
$$;


--
-- Name: add_project_access_key(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE OR REPLACE FUNCTION public.add_project_access_key() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO madi_lumi_users.project_access_keys (project_id, access_key)
    VALUES (NEW.project_id, gen_random_uuid());
    RETURN NEW;
END;
$$;


--
-- Name: project_access_keys; Type: TABLE; Schema: madi_lumi_users; Owner: -
--

CREATE TABLE IF NOT EXISTS madi_lumi_users.project_access_keys (
    project_id integer NOT NULL,
    access_key uuid DEFAULT gen_random_uuid() NOT NULL
);


--
-- Name: project_users; Type: TABLE; Schema: madi_lumi_users; Owner: -
--

CREATE TABLE IF NOT EXISTS madi_lumi_users.project_users (
    project_id integer NOT NULL,
    user_id character varying NOT NULL,
    is_owner boolean DEFAULT false NOT NULL,
    joined_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: projects; Type: TABLE; Schema: madi_lumi_users; Owner: -
--

CREATE TABLE IF NOT EXISTS madi_lumi_users.projects (
    project_id integer NOT NULL,
    project_name character varying(255) NOT NULL,
    creation_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: projects_project_id_seq; Type: SEQUENCE; Schema: madi_lumi_users; Owner: -
--

CREATE SEQUENCE IF NOT EXISTS madi_lumi_users.projects_project_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: projects_project_id_seq; Type: SEQUENCE OWNED BY; Schema: madi_lumi_users; Owner: -
--

ALTER SEQUENCE madi_lumi_users.projects_project_id_seq OWNED BY madi_lumi_users.projects.project_id;


--
-- Name: annotation_analyte; Type: TABLE; Schema: madi_results; Owner: -
--

CREATE TABLE IF NOT EXISTS madi_results.annotation_analyte (
    project_id integer NOT NULL,
    study_accession text NOT NULL,
    experiment_accession text NOT NULL,
    analyte_type text NOT NULL,
    analyte text NOT NULL,
    source text,
    virus_bacterial_strain text,
    catalog_number text,
    batch_lot text,
    reagent_acq_date date,
    family text,
    updated_by text,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT annotation_analyte_analyte_type_check CHECK ((analyte_type = ANY (ARRAY['antigen'::text, 'feature'::text])))
);


--
-- Name: TABLE annotation_analyte; Type: COMMENT; Schema: madi_results; Owner: -
--

COMMENT ON TABLE madi_results.annotation_analyte IS 'Descriptive annotation for antigens and features, keyed at (project, study, experiment). Not fit config.';


--
-- Name: COLUMN annotation_analyte.family; Type: COMMENT; Schema: madi_results; Owner: -
--

COMMENT ON COLUMN madi_results.annotation_analyte.family IS 'Categorization / class of the antigen or feature (formerly antigen_family).';


--
-- Name: annotation_level; Type: TABLE; Schema: madi_results; Owner: -
--

CREATE TABLE IF NOT EXISTS madi_results.annotation_level (
    project_id integer NOT NULL,
    study_accession text NOT NULL,
    experiment_accession text NOT NULL,
    variable text NOT NULL,
    level text NOT NULL,
    description text,
    is_referent boolean DEFAULT false NOT NULL,
    updated_by text,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT annotation_level_variable_check CHECK ((variable = ANY (ARRAY['timeperiod'::text, 'agroup'::text])))
);


--
-- Name: TABLE annotation_level; Type: COMMENT; Schema: madi_results; Owner: -
--

COMMENT ON TABLE madi_results.annotation_level IS 'Per-level description + referent flag for xmap_sample.timeperiod and .agroup, keyed at (project, study, experiment).';


--
-- Name: annotation_order; Type: TABLE; Schema: madi_results; Owner: -
--

CREATE TABLE IF NOT EXISTS madi_results.annotation_order (
    project_id integer NOT NULL,
    study_accession text NOT NULL,
    experiment_accession text NOT NULL,
    dimension text NOT NULL,
    ordered_csv text DEFAULT ''::text NOT NULL,
    updated_by text,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT annotation_order_dimension_check CHECK ((dimension = ANY (ARRAY['antigen'::text, 'feature'::text, 'timeperiod'::text, 'agroup'::text])))
);


--
-- Name: TABLE annotation_order; Type: COMMENT; Schema: madi_results; Owner: -
--

COMMENT ON TABLE madi_results.annotation_order IS 'User-defined display order (comma-separated) per dimension (antigen/feature/timeperiod/agroup), keyed at (project, study, experiment).';


--
-- Name: xmap_antigen_family_id_seq; Type: SEQUENCE; Schema: madi_results; Owner: -
--

CREATE SEQUENCE IF NOT EXISTS madi_results.xmap_antigen_family_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: xmap_antigen_family; Type: TABLE; Schema: madi_results; Owner: -
--

CREATE TABLE IF NOT EXISTS madi_results.xmap_antigen_family (
    xmap_antigen_family_id bigint DEFAULT nextval('madi_results.xmap_antigen_family_id_seq'::regclass) NOT NULL,
    study_accession character varying(15) NOT NULL,
    antigen character varying(64) NOT NULL,
    antigen_family character varying(15),
    standard_curve_concentration numeric DEFAULT 10000,
    antigen_name text,
    virus_bacterial_strain text,
    antigen_source text,
    catalog_number text,
    l_asy_min_constraint numeric,
    l_asy_max_constraint numeric,
    l_asy_constraint_method character varying(40),
    experiment_accession character varying(15),
    project_id integer,
    feature character varying(15),
    model_form_list character varying(512) DEFAULT 'Y5, Yd5, Y4, Yd4, Ygomp4'::character varying NOT NULL,
    pcov_threshold integer DEFAULT 15 NOT NULL,
    concentration_unit_reported character varying(100) DEFAULT 'AU'::character varying
);


--
-- Name: curve_lookup; Type: TABLE; Schema: madi_results; Owner: -
--

CREATE TABLE IF NOT EXISTS madi_results.curve_lookup (
    curve_id bigint NOT NULL,
    project_id integer DEFAULT 0 NOT NULL,
    study_accession character varying(15) NOT NULL,
    experiment_accession character varying(15) NOT NULL,
    plateid character varying(100) NOT NULL,
    plate character varying(40) NOT NULL,
    nominal_sample_dilution character varying(128) NOT NULL,
    feature character varying(15) DEFAULT '__none__'::character varying NOT NULL,
    antigen character varying(64) DEFAULT '__none__'::character varying NOT NULL,
    source character varying(25) DEFAULT '__none__'::character varying NOT NULL,
    wavelength character varying(15) DEFAULT '__none__'::character varying NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    masked boolean DEFAULT false NOT NULL,
    mask_reason text,
    multiplate_group_id uuid NOT NULL,
    CONSTRAINT curve_lookup_real_project_chk CHECK ((project_id > 0))
);


--
-- Name: xmap_buffer; Type: TABLE; Schema: madi_results; Owner: -
--

CREATE TABLE IF NOT EXISTS madi_results.xmap_buffer (
    xmap_buffer_id bigint NOT NULL,
    study_accession character varying(15) NOT NULL,
    experiment_accession character varying(15) NOT NULL,
    plate_id character varying(640) NOT NULL,
    well character varying(6) NOT NULL,
    stype character varying(6) NOT NULL,
    pctaggbeads numeric(8,0),
    samplingerrors character varying(64),
    antigen character varying(64) NOT NULL,
    antibody_mfi numeric(12,4),
    antibody_n integer,
    antibody_name character varying(15),
    dilution numeric(9,0) DEFAULT 1 NOT NULL,
    feature character varying(15),
    project_id integer,
    plateid character varying(128),
    nominal_sample_dilution character varying(128),
    plate character varying(15),
    wavelength character varying(15),
    sampleid character varying(15),
    source character varying(25),
    masked boolean DEFAULT false NOT NULL,
    mask_reason text
);


--
-- Name: blank_for_fit; Type: VIEW; Schema: madi_results; Owner: -
--

CREATE OR REPLACE VIEW madi_results.blank_for_fit AS
 SELECT cl.curve_id,
    cl.multiplate_group_id,
    b.project_id,
    b.study_accession,
    b.experiment_accession,
    cl.antigen,
    cl.feature,
    cl.source,
    cl.wavelength,
    cl.nominal_sample_dilution,
    b.plate,
    b.plateid,
    b.well,
    b.source AS blank_source,
    b.antibody_mfi AS mfi,
    b.antibody_n,
    COALESCE(b.masked, false) AS masked,
    b.mask_reason
   FROM (madi_results.xmap_buffer b
     JOIN madi_results.curve_lookup cl ON (((cl.project_id = b.project_id) AND ((cl.study_accession)::text = (b.study_accession)::text) AND ((cl.experiment_accession)::text = (b.experiment_accession)::text) AND ((cl.plateid)::text = (b.plateid)::text) AND ((cl.plate)::text = (b.plate)::text) AND ((cl.nominal_sample_dilution)::text = (b.nominal_sample_dilution)::text) AND ((cl.wavelength)::text = (COALESCE(b.wavelength, '__none__'::character varying))::text) AND ((cl.antigen)::text = (COALESCE(b.antigen, '__none__'::character varying))::text) AND ((cl.feature)::text = (COALESCE(b.feature, '__none__'::character varying))::text) AND (cl.masked = false))));


--
-- Name: xmap_header; Type: TABLE; Schema: madi_results; Owner: -
--

CREATE TABLE IF NOT EXISTS madi_results.xmap_header (
    xmap_header_id bigint NOT NULL,
    study_accession character varying(15) NOT NULL,
    experiment_accession character varying(15) NOT NULL,
    plate_id character varying(640) NOT NULL,
    file_name character varying(1028),
    acquisition_date timestamp with time zone,
    reader_serial_number character varying(64),
    rp1_pmt_volts numeric(8,0),
    rp1_target numeric(8,0),
    auth0_user text,
    workspace_id bigint,
    plateid character varying(2024),
    plate character varying(15),
    sample_dilution_factor numeric,
    n_wells numeric,
    assay_response_variable character varying(48),
    assay_independent_variable character varying(48),
    nominal_sample_dilution character varying(128),
    project_id integer,
    wavelengths character varying(30),
    autoloading_range character varying(30),
    absorbance_id character varying(30),
    masked boolean DEFAULT false NOT NULL,
    mask_reason text
);


--
-- Name: calib_recalc_flag; Type: TABLE; Schema: madi_results; Owner: -
--

CREATE TABLE IF NOT EXISTS madi_results.calib_recalc_flag (
    curve_id bigint NOT NULL,
    reason text NOT NULL,
    flagged_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: xmap_control; Type: TABLE; Schema: madi_results; Owner: -
--

CREATE TABLE IF NOT EXISTS madi_results.xmap_control (
    xmap_control_id bigint NOT NULL,
    study_accession character varying(15) NOT NULL,
    experiment_accession character varying(15) NOT NULL,
    plate_id character varying(640) NOT NULL,
    well character varying(6) NOT NULL,
    stype character varying(6) NOT NULL,
    sampleid character varying(15) NOT NULL,
    source character varying(25),
    dilution numeric(9,0),
    pctaggbeads numeric(8,0),
    samplingerrors character varying(64),
    antigen character varying(64) NOT NULL,
    antibody_mfi numeric(12,4),
    antibody_n integer,
    antibody_name character varying(15),
    feature character varying(15),
    project_id integer,
    plateid character varying(128),
    nominal_sample_dilution character varying(128),
    plate character varying(15),
    wavelength character varying(15),
    masked boolean DEFAULT false NOT NULL,
    mask_reason text
);


--
-- Name: control_for_fit; Type: VIEW; Schema: madi_results; Owner: -
--

CREATE OR REPLACE VIEW madi_results.control_for_fit AS
 SELECT cl.curve_id,
    cl.multiplate_group_id,
    c.project_id,
    c.study_accession,
    c.experiment_accession,
    cl.antigen,
    cl.feature,
    cl.source,
    cl.wavelength,
    cl.nominal_sample_dilution,
    c.plate,
    c.plateid,
    c.well,
    c.sampleid,
    c.source AS control_source,
    c.dilution,
    c.antibody_mfi AS mfi,
    c.antibody_n,
    c.masked,
    c.mask_reason
   FROM (madi_results.xmap_control c
     JOIN madi_results.curve_lookup cl ON (((cl.project_id = c.project_id) AND ((cl.study_accession)::text = (c.study_accession)::text) AND ((cl.experiment_accession)::text = (c.experiment_accession)::text) AND ((cl.plateid)::text = (c.plateid)::text) AND ((cl.plate)::text = (c.plate)::text) AND ((cl.nominal_sample_dilution)::text = (c.nominal_sample_dilution)::text) AND ((cl.wavelength)::text = (COALESCE(c.wavelength, '__none__'::character varying))::text) AND ((cl.antigen)::text = (COALESCE(c.antigen, '__none__'::character varying))::text) AND ((cl.feature)::text = (COALESCE(c.feature, '__none__'::character varying))::text) AND (cl.masked = false))));


--
-- Name: curve_lookup_unmasked; Type: VIEW; Schema: madi_results; Owner: -
--

CREATE OR REPLACE VIEW madi_results.curve_lookup_unmasked AS
 SELECT curve_lookup.curve_id,
    curve_lookup.multiplate_group_id,
    curve_lookup.project_id,
    curve_lookup.study_accession,
    curve_lookup.experiment_accession,
    curve_lookup.plateid,
    curve_lookup.plate,
    curve_lookup.nominal_sample_dilution,
    curve_lookup.feature,
    curve_lookup.antigen,
    curve_lookup.source,
    curve_lookup.wavelength,
    curve_lookup.created_at
   FROM madi_results.curve_lookup
  WHERE (curve_lookup.masked = false);


--
-- Name: source_alias; Type: TABLE; Schema: madi_results; Owner: -
--

CREATE TABLE IF NOT EXISTS madi_results.source_alias (
    raw_source character varying(64) NOT NULL,
    canonical_source character varying(64) NOT NULL,
    note text,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: curve_lookup_curve_id_seq; Type: SEQUENCE; Schema: madi_results; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid = 'madi_results.curve_lookup'::regclass AND attname = 'curve_id' AND attidentity <> '') THEN
    ALTER TABLE madi_results.curve_lookup ALTER COLUMN curve_id ADD GENERATED ALWAYS AS IDENTITY (
        SEQUENCE NAME madi_results.curve_lookup_curve_id_seq
        START WITH 1
        INCREMENT BY 1
        NO MINVALUE
        NO MAXVALUE
        CACHE 1
    );
    END IF;
END $do$;


--
-- Name: xmap_sample; Type: TABLE; Schema: madi_results; Owner: -
--

CREATE TABLE IF NOT EXISTS madi_results.xmap_sample (
    xmap_sample_id bigint NOT NULL,
    study_accession character varying(15) NOT NULL,
    experiment_accession character varying(15) NOT NULL,
    plate_id character varying(640) NOT NULL,
    timeperiod character varying(40),
    patientid character varying(15),
    well character varying(6) NOT NULL,
    stype character varying(6) NOT NULL,
    sampleid character varying(15) NOT NULL,
    id_imi character varying(15),
    agroup character varying(40),
    dilution numeric(9,0) NOT NULL,
    pctaggbeads numeric(8,0),
    samplingerrors character varying(64),
    antigen character varying(64) NOT NULL,
    antibody_mfi numeric(12,4),
    antibody_n integer,
    antibody_name character varying(15),
    feature character varying(15),
    gate_class character varying(25),
    antibody_au double precision,
    antibody_au_se double precision,
    reference_dilution numeric,
    gate_class_dil character varying(25),
    norm_mfi numeric DEFAULT 0.1,
    in_linear_region boolean,
    gate_class_loq character varying(25),
    in_quantifiable_range boolean,
    gate_class_linear_region character varying(50),
    quality_score numeric,
    sample_dilution_factor numeric,
    predicted_concentration numeric,
    nominal_sample_dilution character varying(128),
    project_id integer,
    plateid character varying(128),
    plate character varying(15),
    wavelength character varying(15),
    source character varying(25),
    masked boolean DEFAULT false NOT NULL,
    mask_reason text
);


--
-- Name: sample_for_fit; Type: VIEW; Schema: madi_results; Owner: -
--

CREATE OR REPLACE VIEW madi_results.sample_for_fit AS
 SELECT cl.curve_id,
    cl.multiplate_group_id,
    s.project_id,
    s.study_accession,
    s.experiment_accession,
    cl.antigen,
    cl.feature,
    cl.source,
    cl.wavelength,
    cl.nominal_sample_dilution,
    s.plate,
    s.plateid,
    s.well,
    s.sampleid,
    s.patientid,
    s.timeperiod,
    s.source AS sample_source,
    s.dilution,
    s.antibody_mfi AS mfi,
    s.antibody_n,
    s.agroup
   FROM (madi_results.xmap_sample s
     JOIN madi_results.curve_lookup cl ON (((cl.project_id = s.project_id) AND ((cl.study_accession)::text = (s.study_accession)::text) AND ((cl.experiment_accession)::text = (s.experiment_accession)::text) AND ((cl.plateid)::text = (s.plateid)::text) AND ((cl.plate)::text = (s.plate)::text) AND ((cl.nominal_sample_dilution)::text = (s.nominal_sample_dilution)::text) AND ((cl.wavelength)::text = (COALESCE(s.wavelength, '__none__'::character varying))::text) AND ((cl.antigen)::text = (COALESCE(s.antigen, '__none__'::character varying))::text) AND ((cl.feature)::text = (COALESCE(s.feature, '__none__'::character varying))::text) AND (cl.masked = false))))
  WHERE (s.masked = false);


--
-- Name: xmap_standard; Type: TABLE; Schema: madi_results; Owner: -
--

CREATE TABLE IF NOT EXISTS madi_results.xmap_standard (
    xmap_standard_id bigint NOT NULL,
    study_accession character varying(15) NOT NULL,
    experiment_accession character varying(15) NOT NULL,
    plate_id character varying(640) NOT NULL,
    well character varying(6) NOT NULL,
    stype character varying(6) NOT NULL,
    sampleid character varying(15) NOT NULL,
    source character varying(25),
    dilution numeric(9,0) NOT NULL,
    pctaggbeads numeric(9,0),
    samplingerrors character varying(64),
    antigen character varying(64) NOT NULL,
    antibody_mfi numeric(12,4),
    antibody_n integer,
    antibody_name character varying(15),
    feature character varying(15),
    predicted_mfi numeric,
    project_id integer,
    plateid character varying(128),
    nominal_sample_dilution character varying(128),
    plate character varying(15),
    wavelength character varying(15),
    masked boolean DEFAULT false NOT NULL,
    mask_reason text
);


--
-- Name: standard_for_fit; Type: VIEW; Schema: madi_results; Owner: -
--

CREATE OR REPLACE VIEW madi_results.standard_for_fit AS
 SELECT cl.curve_id,
    cl.multiplate_group_id,
    s.project_id,
    s.study_accession,
    s.experiment_accession,
    cl.antigen,
    cl.feature,
    cl.source,
    cl.wavelength,
    cl.nominal_sample_dilution,
    s.plate,
    s.plateid,
    s.well,
    s.dilution,
    s.antibody_mfi AS mfi,
    s.antibody_n,
    COALESCE(s.masked, false) AS masked,
    s.mask_reason
   FROM (madi_results.xmap_standard s
     JOIN madi_results.curve_lookup cl ON (((cl.project_id = s.project_id) AND ((cl.study_accession)::text = (s.study_accession)::text) AND ((cl.experiment_accession)::text = (s.experiment_accession)::text) AND ((cl.plateid)::text = (s.plateid)::text) AND ((cl.plate)::text = (s.plate)::text) AND ((cl.nominal_sample_dilution)::text = (s.nominal_sample_dilution)::text) AND ((cl.source)::text = (COALESCE(s.source, '__none__'::character varying))::text) AND ((cl.wavelength)::text = (COALESCE(s.wavelength, '__none__'::character varying))::text) AND ((cl.antigen)::text = (COALESCE(s.antigen, '__none__'::character varying))::text) AND ((cl.feature)::text = (COALESCE(s.feature, '__none__'::character varying))::text) AND (cl.masked = false))));


--
-- Name: xmap_buffer_xmap_buffer_id_seq; Type: SEQUENCE; Schema: madi_results; Owner: -
--

CREATE SEQUENCE IF NOT EXISTS madi_results.xmap_buffer_xmap_buffer_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: xmap_buffer_xmap_buffer_id_seq; Type: SEQUENCE OWNED BY; Schema: madi_results; Owner: -
--

ALTER SEQUENCE madi_results.xmap_buffer_xmap_buffer_id_seq OWNED BY madi_results.xmap_buffer.xmap_buffer_id;


--
-- Name: xmap_control_xmap_control_id_seq; Type: SEQUENCE; Schema: madi_results; Owner: -
--

CREATE SEQUENCE IF NOT EXISTS madi_results.xmap_control_xmap_control_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: xmap_control_xmap_control_id_seq; Type: SEQUENCE OWNED BY; Schema: madi_results; Owner: -
--

ALTER SEQUENCE madi_results.xmap_control_xmap_control_id_seq OWNED BY madi_results.xmap_control.xmap_control_id;


--
-- Name: xmap_header_xmap_header_id_seq; Type: SEQUENCE; Schema: madi_results; Owner: -
--

CREATE SEQUENCE IF NOT EXISTS madi_results.xmap_header_xmap_header_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: xmap_header_xmap_header_id_seq; Type: SEQUENCE OWNED BY; Schema: madi_results; Owner: -
--

ALTER SEQUENCE madi_results.xmap_header_xmap_header_id_seq OWNED BY madi_results.xmap_header.xmap_header_id;


--
-- Name: xmap_planned_visit; Type: TABLE; Schema: madi_results; Owner: -
--

CREATE TABLE IF NOT EXISTS madi_results.xmap_planned_visit (
    xmap_timeperiod integer NOT NULL,
    study_accession character varying(15) NOT NULL,
    timepoint_name character varying(125),
    subtype character varying(50),
    type character varying(50) NOT NULL,
    planned_visit_accession character varying(15),
    order_number integer,
    min_start_day real,
    max_start_day real,
    end_rule character varying(256),
    start_rule character varying(256),
    timepoint_unit character(125),
    project_id integer
);


--
-- Name: TABLE xmap_planned_visit; Type: COMMENT; Schema: madi_results; Owner: -
--

COMMENT ON TABLE madi_results.xmap_planned_visit IS 'Describes an STUDY indicated encounter with a SUBJECT.';


--
-- Name: COLUMN xmap_planned_visit.xmap_timeperiod; Type: COMMENT; Schema: madi_results; Owner: -
--

COMMENT ON COLUMN madi_results.xmap_planned_visit.xmap_timeperiod IS 'Primary key';


--
-- Name: COLUMN xmap_planned_visit.study_accession; Type: COMMENT; Schema: madi_results; Owner: -
--

COMMENT ON COLUMN madi_results.xmap_planned_visit.study_accession IS 'Foreign key reference to the STUDY table';


--
-- Name: COLUMN xmap_planned_visit.timepoint_name; Type: COMMENT; Schema: madi_results; Owner: -
--

COMMENT ON COLUMN madi_results.xmap_planned_visit.timepoint_name IS 'Name of timepoint';


--
-- Name: COLUMN xmap_planned_visit.order_number; Type: COMMENT; Schema: madi_results; Owner: -
--

COMMENT ON COLUMN madi_results.xmap_planned_visit.order_number IS 'Order of event';


--
-- Name: COLUMN xmap_planned_visit.min_start_day; Type: COMMENT; Schema: madi_results; Owner: -
--

COMMENT ON COLUMN madi_results.xmap_planned_visit.min_start_day IS 'Initial day in the study timeline';


--
-- Name: COLUMN xmap_planned_visit.max_start_day; Type: COMMENT; Schema: madi_results; Owner: -
--

COMMENT ON COLUMN madi_results.xmap_planned_visit.max_start_day IS ' Last day that the visit may occur';


--
-- Name: COLUMN xmap_planned_visit.end_rule; Type: COMMENT; Schema: madi_results; Owner: -
--

COMMENT ON COLUMN madi_results.xmap_planned_visit.end_rule IS 'Description of the conditions that define the end of a Planned Visit.';


--
-- Name: COLUMN xmap_planned_visit.start_rule; Type: COMMENT; Schema: madi_results; Owner: -
--

COMMENT ON COLUMN madi_results.xmap_planned_visit.start_rule IS 'Description of the conditions that define the beginning of a Planned Visit.';


--
-- Name: xmap_planned_visit_xmap_timeperiod_seq; Type: SEQUENCE; Schema: madi_results; Owner: -
--

CREATE SEQUENCE IF NOT EXISTS madi_results.xmap_planned_visit_xmap_timeperiod_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: xmap_planned_visit_xmap_timeperiod_seq; Type: SEQUENCE OWNED BY; Schema: madi_results; Owner: -
--

ALTER SEQUENCE madi_results.xmap_planned_visit_xmap_timeperiod_seq OWNED BY madi_results.xmap_planned_visit.xmap_timeperiod;


--
-- Name: xmap_sample_xmap_sample_id_seq; Type: SEQUENCE; Schema: madi_results; Owner: -
--

CREATE SEQUENCE IF NOT EXISTS madi_results.xmap_sample_xmap_sample_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: xmap_sample_xmap_sample_id_seq; Type: SEQUENCE OWNED BY; Schema: madi_results; Owner: -
--

ALTER SEQUENCE madi_results.xmap_sample_xmap_sample_id_seq OWNED BY madi_results.xmap_sample.xmap_sample_id;


--
-- Name: xmap_standard_xmap_standard_id_seq; Type: SEQUENCE; Schema: madi_results; Owner: -
--

CREATE SEQUENCE IF NOT EXISTS madi_results.xmap_standard_xmap_standard_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: xmap_standard_xmap_standard_id_seq; Type: SEQUENCE OWNED BY; Schema: madi_results; Owner: -
--

ALTER SEQUENCE madi_results.xmap_standard_xmap_standard_id_seq OWNED BY madi_results.xmap_standard.xmap_standard_id;


--
-- Name: xmap_users; Type: TABLE; Schema: madi_results; Owner: -
--

CREATE TABLE IF NOT EXISTS madi_results.xmap_users (
    xmap_users_id bigint NOT NULL,
    auth0_user text,
    project_name text,
    workspace_id bigint NOT NULL
);


--
-- Name: xmap_users_workspace_id_seq; Type: SEQUENCE; Schema: madi_results; Owner: -
--

CREATE SEQUENCE IF NOT EXISTS madi_results.xmap_users_workspace_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: xmap_users_workspace_id_seq; Type: SEQUENCE OWNED BY; Schema: madi_results; Owner: -
--

ALTER SEQUENCE madi_results.xmap_users_workspace_id_seq OWNED BY madi_results.xmap_users.workspace_id;


--
-- Name: xmap_users_xmap_users_id_seq; Type: SEQUENCE; Schema: madi_results; Owner: -
--

CREATE SEQUENCE IF NOT EXISTS madi_results.xmap_users_xmap_users_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: xmap_users_xmap_users_id_seq; Type: SEQUENCE OWNED BY; Schema: madi_results; Owner: -
--

ALTER SEQUENCE madi_results.xmap_users_xmap_users_id_seq OWNED BY madi_results.xmap_users.xmap_users_id;


--
-- Name: projects project_id; Type: DEFAULT; Schema: madi_lumi_users; Owner: -
--

ALTER TABLE ONLY madi_lumi_users.projects ALTER COLUMN project_id SET DEFAULT nextval('madi_lumi_users.projects_project_id_seq'::regclass);


--
-- Name: xmap_buffer xmap_buffer_id; Type: DEFAULT; Schema: madi_results; Owner: -
--

ALTER TABLE ONLY madi_results.xmap_buffer ALTER COLUMN xmap_buffer_id SET DEFAULT nextval('madi_results.xmap_buffer_xmap_buffer_id_seq'::regclass);


--
-- Name: xmap_control xmap_control_id; Type: DEFAULT; Schema: madi_results; Owner: -
--

ALTER TABLE ONLY madi_results.xmap_control ALTER COLUMN xmap_control_id SET DEFAULT nextval('madi_results.xmap_control_xmap_control_id_seq'::regclass);


--
-- Name: xmap_header xmap_header_id; Type: DEFAULT; Schema: madi_results; Owner: -
--

ALTER TABLE ONLY madi_results.xmap_header ALTER COLUMN xmap_header_id SET DEFAULT nextval('madi_results.xmap_header_xmap_header_id_seq'::regclass);


--
-- Name: xmap_planned_visit xmap_timeperiod; Type: DEFAULT; Schema: madi_results; Owner: -
--

ALTER TABLE ONLY madi_results.xmap_planned_visit ALTER COLUMN xmap_timeperiod SET DEFAULT nextval('madi_results.xmap_planned_visit_xmap_timeperiod_seq'::regclass);


--
-- Name: xmap_sample xmap_sample_id; Type: DEFAULT; Schema: madi_results; Owner: -
--

ALTER TABLE ONLY madi_results.xmap_sample ALTER COLUMN xmap_sample_id SET DEFAULT nextval('madi_results.xmap_sample_xmap_sample_id_seq'::regclass);


--
-- Name: xmap_standard xmap_standard_id; Type: DEFAULT; Schema: madi_results; Owner: -
--

ALTER TABLE ONLY madi_results.xmap_standard ALTER COLUMN xmap_standard_id SET DEFAULT nextval('madi_results.xmap_standard_xmap_standard_id_seq'::regclass);


--
-- Name: xmap_users xmap_users_id; Type: DEFAULT; Schema: madi_results; Owner: -
--

ALTER TABLE ONLY madi_results.xmap_users ALTER COLUMN xmap_users_id SET DEFAULT nextval('madi_results.xmap_users_xmap_users_id_seq'::regclass);


--
-- Name: xmap_users workspace_id; Type: DEFAULT; Schema: madi_results; Owner: -
--

ALTER TABLE ONLY madi_results.xmap_users ALTER COLUMN workspace_id SET DEFAULT nextval('madi_results.xmap_users_workspace_id_seq'::regclass);


--
-- Name: project_access_keys project_access_keys_project_id_key; Type: CONSTRAINT; Schema: madi_lumi_users; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'project_access_keys_project_id_key' AND conrelid = 'madi_lumi_users.project_access_keys'::regclass) THEN
    ALTER TABLE ONLY madi_lumi_users.project_access_keys
        ADD CONSTRAINT project_access_keys_project_id_key UNIQUE (project_id);
    END IF;
END $do$;


--
-- Name: project_users project_users_pkey; Type: CONSTRAINT; Schema: madi_lumi_users; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'project_users_pkey' AND conrelid = 'madi_lumi_users.project_users'::regclass) THEN
    ALTER TABLE ONLY madi_lumi_users.project_users
        ADD CONSTRAINT project_users_pkey PRIMARY KEY (project_id, user_id);
    END IF;
END $do$;


--
-- Name: projects projects_pkey; Type: CONSTRAINT; Schema: madi_lumi_users; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'projects_pkey' AND conrelid = 'madi_lumi_users.projects'::regclass) THEN
    ALTER TABLE ONLY madi_lumi_users.projects
        ADD CONSTRAINT projects_pkey PRIMARY KEY (project_id);
    END IF;
END $do$;


--
-- Name: annotation_analyte annotation_analyte_pk; Type: CONSTRAINT; Schema: madi_results; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'annotation_analyte_pk' AND conrelid = 'madi_results.annotation_analyte'::regclass) THEN
    ALTER TABLE ONLY madi_results.annotation_analyte
        ADD CONSTRAINT annotation_analyte_pk PRIMARY KEY (project_id, study_accession, experiment_accession, analyte_type, analyte);
    END IF;
END $do$;


--
-- Name: annotation_level annotation_level_pk; Type: CONSTRAINT; Schema: madi_results; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'annotation_level_pk' AND conrelid = 'madi_results.annotation_level'::regclass) THEN
    ALTER TABLE ONLY madi_results.annotation_level
        ADD CONSTRAINT annotation_level_pk PRIMARY KEY (project_id, study_accession, experiment_accession, variable, level);
    END IF;
END $do$;


--
-- Name: annotation_order annotation_order_pk; Type: CONSTRAINT; Schema: madi_results; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'annotation_order_pk' AND conrelid = 'madi_results.annotation_order'::regclass) THEN
    ALTER TABLE ONLY madi_results.annotation_order
        ADD CONSTRAINT annotation_order_pk PRIMARY KEY (project_id, study_accession, experiment_accession, dimension);
    END IF;
END $do$;


--
-- Name: calib_recalc_flag calib_recalc_flag_pkey; Type: CONSTRAINT; Schema: madi_results; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'calib_recalc_flag_pkey' AND conrelid = 'madi_results.calib_recalc_flag'::regclass) THEN
    ALTER TABLE ONLY madi_results.calib_recalc_flag
        ADD CONSTRAINT calib_recalc_flag_pkey PRIMARY KEY (curve_id);
    END IF;
END $do$;


--
-- Name: curve_lookup curve_lookup_nk; Type: CONSTRAINT; Schema: madi_results; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'curve_lookup_nk' AND conrelid = 'madi_results.curve_lookup'::regclass) THEN
    ALTER TABLE ONLY madi_results.curve_lookup
        ADD CONSTRAINT curve_lookup_nk UNIQUE (project_id, study_accession, experiment_accession, plateid, plate, nominal_sample_dilution, source, wavelength, antigen, feature);
    END IF;
END $do$;


--
-- Name: curve_lookup curve_lookup_pkey; Type: CONSTRAINT; Schema: madi_results; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'curve_lookup_pkey' AND conrelid = 'madi_results.curve_lookup'::regclass) THEN
    ALTER TABLE ONLY madi_results.curve_lookup
        ADD CONSTRAINT curve_lookup_pkey PRIMARY KEY (curve_id);
    END IF;
END $do$;


--
-- Name: source_alias source_alias_pkey; Type: CONSTRAINT; Schema: madi_results; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'source_alias_pkey' AND conrelid = 'madi_results.source_alias'::regclass) THEN
    ALTER TABLE ONLY madi_results.source_alias
        ADD CONSTRAINT source_alias_pkey PRIMARY KEY (raw_source);
    END IF;
END $do$;


--
-- Name: xmap_antigen_family xmap_antigen_family_pkey; Type: CONSTRAINT; Schema: madi_results; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'xmap_antigen_family_pkey' AND conrelid = 'madi_results.xmap_antigen_family'::regclass) THEN
    ALTER TABLE ONLY madi_results.xmap_antigen_family
        ADD CONSTRAINT xmap_antigen_family_pkey PRIMARY KEY (xmap_antigen_family_id);
    END IF;
END $do$;


--
-- Name: xmap_buffer xmap_buffer_pkey; Type: CONSTRAINT; Schema: madi_results; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'xmap_buffer_pkey' AND conrelid = 'madi_results.xmap_buffer'::regclass) THEN
    ALTER TABLE ONLY madi_results.xmap_buffer
        ADD CONSTRAINT xmap_buffer_pkey PRIMARY KEY (xmap_buffer_id);
    END IF;
END $do$;


--
-- Name: xmap_control xmap_control_pkey; Type: CONSTRAINT; Schema: madi_results; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'xmap_control_pkey' AND conrelid = 'madi_results.xmap_control'::regclass) THEN
    ALTER TABLE ONLY madi_results.xmap_control
        ADD CONSTRAINT xmap_control_pkey PRIMARY KEY (xmap_control_id);
    END IF;
END $do$;


--
-- Name: xmap_header xmap_headerr_pkey; Type: CONSTRAINT; Schema: madi_results; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'xmap_headerr_pkey' AND conrelid = 'madi_results.xmap_header'::regclass) THEN
    ALTER TABLE ONLY madi_results.xmap_header
        ADD CONSTRAINT xmap_headerr_pkey PRIMARY KEY (xmap_header_id);
    END IF;
END $do$;


--
-- Name: xmap_planned_visit xmap_planned_visit_pkey; Type: CONSTRAINT; Schema: madi_results; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'xmap_planned_visit_pkey' AND conrelid = 'madi_results.xmap_planned_visit'::regclass) THEN
    ALTER TABLE ONLY madi_results.xmap_planned_visit
        ADD CONSTRAINT xmap_planned_visit_pkey PRIMARY KEY (xmap_timeperiod);
    END IF;
END $do$;


--
-- Name: xmap_sample xmap_sample_pkey; Type: CONSTRAINT; Schema: madi_results; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'xmap_sample_pkey' AND conrelid = 'madi_results.xmap_sample'::regclass) THEN
    ALTER TABLE ONLY madi_results.xmap_sample
        ADD CONSTRAINT xmap_sample_pkey PRIMARY KEY (xmap_sample_id);
    END IF;
END $do$;


--
-- Name: xmap_standard xmap_standard_pkey; Type: CONSTRAINT; Schema: madi_results; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'xmap_standard_pkey' AND conrelid = 'madi_results.xmap_standard'::regclass) THEN
    ALTER TABLE ONLY madi_results.xmap_standard
        ADD CONSTRAINT xmap_standard_pkey PRIMARY KEY (xmap_standard_id);
    END IF;
END $do$;


--
-- Name: xmap_users xmap_users_pkey; Type: CONSTRAINT; Schema: madi_results; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'xmap_users_pkey' AND conrelid = 'madi_results.xmap_users'::regclass) THEN
    ALTER TABLE ONLY madi_results.xmap_users
        ADD CONSTRAINT xmap_users_pkey PRIMARY KEY (xmap_users_id);
    END IF;
END $do$;


--
-- Name: projects after_project_insert; Type: TRIGGER; Schema: madi_lumi_users; Owner: -
--

DROP TRIGGER IF EXISTS after_project_insert ON madi_lumi_users.projects;
CREATE TRIGGER after_project_insert AFTER INSERT ON madi_lumi_users.projects FOR EACH ROW EXECUTE FUNCTION public.add_project_access_key();


--
-- Name: curve_lookup trg_curve_lookup_set_multiplate_group_id; Type: TRIGGER; Schema: madi_results; Owner: -
--

DROP TRIGGER IF EXISTS trg_curve_lookup_set_multiplate_group_id ON madi_results.curve_lookup;
CREATE TRIGGER trg_curve_lookup_set_multiplate_group_id BEFORE INSERT OR UPDATE OF project_id, study_accession, experiment_accession, nominal_sample_dilution, source, wavelength, antigen, feature ON madi_results.curve_lookup FOR EACH ROW EXECUTE FUNCTION madi_results.trg_set_multiplate_group_id();


--
-- Name: project_access_keys project_access_keys_project_id_fkey; Type: FK CONSTRAINT; Schema: madi_lumi_users; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'project_access_keys_project_id_fkey' AND conrelid = 'madi_lumi_users.project_access_keys'::regclass) THEN
    ALTER TABLE ONLY madi_lumi_users.project_access_keys
        ADD CONSTRAINT project_access_keys_project_id_fkey FOREIGN KEY (project_id) REFERENCES madi_lumi_users.projects(project_id);
    END IF;
END $do$;


--
-- Name: project_users project_users_project_id_fkey; Type: FK CONSTRAINT; Schema: madi_lumi_users; Owner: -
--

DO $do$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'project_users_project_id_fkey' AND conrelid = 'madi_lumi_users.project_users'::regclass) THEN
    ALTER TABLE ONLY madi_lumi_users.project_users
        ADD CONSTRAINT project_users_project_id_fkey FOREIGN KEY (project_id) REFERENCES madi_lumi_users.projects(project_id);
    END IF;
END $do$;

-- ----------------------------------------------------------------------------
-- Indexes the live database has and the production dump did not carry (found by
-- the 0.15.0 comparison). curve_lookup_multiplate_group_idx and
-- ix_curve_lookup_group index the same column. The owner decided to KEEP BOTH:
-- curve_lookup is the essential linking table between the raw data and the
-- calib_* tables, and both exist live.
-- ----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS curve_lookup_multiplate_group_idx ON madi_results.curve_lookup USING btree (multiplate_group_id);
CREATE INDEX IF NOT EXISTS ix_curve_lookup_scope ON madi_results.curve_lookup USING btree (project_id, study_accession, experiment_accession);
CREATE INDEX IF NOT EXISTS ix_curve_lookup_group ON madi_results.curve_lookup USING btree (multiplate_group_id);
CREATE UNIQUE INDEX IF NOT EXISTS annotation_level_one_referent ON madi_results.annotation_level USING btree (project_id, study_accession, experiment_accession, variable) WHERE is_referent;
CREATE INDEX IF NOT EXISTS idx_xmap_header_join_cols ON madi_results.xmap_header USING btree (study_accession, experiment_accession, plate_id);
CREATE INDEX IF NOT EXISTS idx_xmap_sample_join_cols ON madi_results.xmap_sample USING btree (study_accession, experiment_accession, plate_id);
