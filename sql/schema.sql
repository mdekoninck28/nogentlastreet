--
-- PostgreSQL database dump
--

\restrict lqiPGm20IUtXydqz58afQCIgsc9SUFtTgdhrZLFdeSwNaq95zSmyIRieSm3bmFu

-- Dumped from database version 16.16 (Debian 16.16-1.pgdg12+1)
-- Dumped by pg_dump version 16.14

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA tenant_c09668b6_95d4_463c_a2e8_5585fe0028af;


--
-- Name: auth_email(); Type: FUNCTION; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE FUNCTION tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.auth_email() RETURNS text
    LANGUAGE sql STABLE
    AS $$
           SELECT email FROM tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.users WHERE id = public.current_end_user_id();
         $$;


--
-- Name: auth_role(); Type: FUNCTION; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE FUNCTION tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.auth_role() RETURNS text
    LANGUAGE sql STABLE
    AS $$
           SELECT COALESCE(current_setting('app.end_user_role', true), 'anon');
         $$;


--
-- Name: auth_uid(); Type: FUNCTION; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE FUNCTION tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.auth_uid() RETURNS uuid
    LANGUAGE sql STABLE
    AS $$
           SELECT public.current_end_user_id();
         $$;


--
-- Name: creer_defi_quotidien_disabled(); Type: FUNCTION; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE FUNCTION tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.creer_defi_quotidien_disabled() RETURNS void
    LANGUAGE plpgsql
    AS $$declare
  v_date   date := date_defi_courante();
  v_rue_id bigint;
begin
  -- Évite les créations concurrentes
  perform pg_advisory_xact_lock(
    hashtext('nogent-la-street-defi')
  );

  -- Défi déjà créé pour ce jour de jeu
  if exists (
    select 1
    from defis_quotidiens d
    where d.date_defi = v_date
  ) then
    return;
  end if;

  -- Rue active non utilisée au cours des 30 derniers jours
  select r.id
  into v_rue_id
  from rues r
  where r.actif = true
    and not exists (
      select 1
      from defis_quotidiens d
      where d.rue_id = r.id
        and d.date_defi between v_date - 30 and v_date - 1
    )
  order by random()
  limit 1;

  -- Sinon, n'importe quelle rue active
  if v_rue_id is null then
    select r.id
    into v_rue_id
    from rues r
    where r.actif = true
    order by random()
    limit 1;
  end if;

  if v_rue_id is null then
    raise exception 'Aucune rue active disponible dans public.rues.';
  end if;

  insert into defis_quotidiens (date_defi, rue_id)
  values (v_date, v_rue_id)
  on conflict (date_defi) do nothing;
end;$$;


--
-- Name: date_defi_courante(); Type: FUNCTION; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE FUNCTION tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.date_defi_courante() RETURNS date
    LANGUAGE sql STABLE
    AS $$
  select ((now() at time zone 'Europe/Paris') - interval '12 hours')::date;
$$;


--
-- Name: generer_defi_quotidien(); Type: FUNCTION; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE FUNCTION tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.generer_defi_quotidien() RETURNS void
    LANGUAGE plpgsql
    AS $$declare
  v_date date;
  v_heure integer;
  v_rue_id bigint;
begin
  -- Récupère la date et l'heure à Paris,
  -- indépendamment du fuseau du serveur.
  v_date := (now() at time zone 'Europe/Paris')::date;

  v_heure := extract(
    hour from (now() at time zone 'Europe/Paris')
  )::integer;

  -- Ne crée pas le défi avant midi, heure de Paris.
  if v_heure < 12 then
    return;
  end if;

  -- Évite de modifier un défi déjà créé pour cette date.
  perform pg_advisory_xact_lock(
    hashtext('nogent-la-street-defi')
  );

  if exists (
    select 1
    from defis_quotidiens d
    where d.date_defi = v_date
  ) then
    return;
  end if;

  -- Choisit une rue active non utilisée au cours
  -- des 7 jours précédents.
  select r.id
  into v_rue_id
  from rues r
  where r.actif = true
    and not exists (
      select 1
      from defis_quotidiens d
      where d.rue_id = r.id
        and d.date_defi between v_date - 30 and v_date - 1
    )
  order by random()
  limit 1;

  -- Si aucune rue n'est disponible, choisit
  -- quand même une rue active.
  if v_rue_id is null then
    select r.id
    into v_rue_id
    from rues r
    where r.actif = true
    order by random()
    limit 1;
  end if;

  if v_rue_id is null then
    raise exception
      'Aucune rue active disponible dans public.rues.';
  end if;

  insert into defis_quotidiens (date_defi, rue_id)
  values (v_date, v_rue_id)
  on conflict (date_defi) do nothing;
end;$$;


SET default_table_access_method = heap;

--
-- Name: defis_quotidiens; Type: TABLE; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.defis_quotidiens (
    date_defi date NOT NULL,
    rue_id bigint NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);
ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.defis_quotidiens ALTER COLUMN date_defi SET (pg_attver=133462127384);
ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.defis_quotidiens ALTER COLUMN rue_id SET (pg_attver=133462127384);
ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.defis_quotidiens ALTER COLUMN created_at SET (pg_attver=133462127384);


--
-- Name: get_defi_courant(); Type: FUNCTION; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE FUNCTION tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.get_defi_courant() RETURNS SETOF tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.defis_quotidiens
    LANGUAGE sql STABLE
    AS $$
  select d.*
  from defis_quotidiens d
  where d.date_defi = date_defi_courante();
$$;


--
-- Name: email_tokens; Type: TABLE; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.email_tokens (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    user_id uuid NOT NULL,
    token_hash text NOT NULL,
    token_type text NOT NULL,
    expires_at timestamp with time zone NOT NULL,
    used_at timestamp with time zone,
    attempts integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT email_tokens_token_type_check CHECK ((token_type = ANY (ARRAY['verification'::text, 'password_reset'::text, 'magic_link'::text, 'phone_verification'::text])))
);


--
-- Name: refresh_tokens; Type: TABLE; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.refresh_tokens (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    user_id uuid NOT NULL,
    token_hash text NOT NULL,
    expires_at timestamp with time zone NOT NULL,
    revoked_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: rues; Type: TABLE; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.rues (
    id bigint NOT NULL,
    nom text NOT NULL,
    indice_1 text NOT NULL,
    indice_2 text NOT NULL,
    indice_3 text NOT NULL,
    actif boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);
ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.rues ALTER COLUMN id SET (pg_attver=133462218344);
ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.rues ALTER COLUMN nom SET (pg_attver=133462218344);
ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.rues ALTER COLUMN indice_1 SET (pg_attver=133462218344);
ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.rues ALTER COLUMN indice_2 SET (pg_attver=133462218344);
ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.rues ALTER COLUMN indice_3 SET (pg_attver=133462218344);
ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.rues ALTER COLUMN actif SET (pg_attver=133462218344);
ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.rues ALTER COLUMN created_at SET (pg_attver=133462218344);


--
-- Name: rues_id_seq; Type: SEQUENCE; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.rues ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.rues_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: storage_objects; Type: TABLE; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.storage_objects (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    key text NOT NULL,
    content_type text,
    size_bytes bigint,
    uploaded_by uuid,
    metadata jsonb DEFAULT '{}'::jsonb,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: storage_shared_prefixes; Type: TABLE; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.storage_shared_prefixes (
    prefix text NOT NULL,
    visibility text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT storage_shared_prefixes_prefix_check CHECK (((prefix <> ''::text) AND ("right"(prefix, 1) = '/'::text) AND ("left"(prefix, 1) <> '/'::text) AND ("left"(prefix, 8) <> 'exports/'::text))),
    CONSTRAINT storage_shared_prefixes_visibility_check CHECK ((visibility = ANY (ARRAY['authenticated'::text, 'public'::text])))
);


--
-- Name: user_identities; Type: TABLE; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.user_identities (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    user_id uuid NOT NULL,
    provider text NOT NULL,
    provider_user_id text NOT NULL,
    identity_data jsonb DEFAULT '{}'::jsonb,
    last_sign_in_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now()
);


--
-- Name: user_passkey_credentials; Type: TABLE; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.user_passkey_credentials (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    user_id uuid NOT NULL,
    credential_id bytea NOT NULL,
    public_key bytea NOT NULL,
    attestation_type text,
    transports text[],
    aaguid bytea,
    sign_count bigint DEFAULT 0 NOT NULL,
    flags smallint DEFAULT 0 NOT NULL,
    nickname text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    last_used_at timestamp with time zone
);


--
-- Name: users; Type: TABLE; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.users (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    email text,
    phone text,
    password_hash text,
    display_name text,
    avatar_url text,
    metadata jsonb DEFAULT '{}'::jsonb,
    provider text DEFAULT 'email'::text,
    provider_user_id text,
    email_confirmed_at timestamp with time zone,
    phone_confirmed_at timestamp with time zone,
    last_sign_in_at timestamp with time zone,
    banned_at timestamp with time zone,
    locale text,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT users_locale_check CHECK (((locale IS NULL) OR (length(locale) <= 35)))
);


--
-- Name: vault_secrets; Type: TABLE; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.vault_secrets (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    name text NOT NULL,
    secret bytea NOT NULL,
    nonce bytea NOT NULL,
    key_version smallint DEFAULT 0 NOT NULL,
    description text DEFAULT ''::text,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now()
);


--
-- Name: webauthn_challenges; Type: TABLE; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.webauthn_challenges (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    user_id uuid,
    purpose text NOT NULL,
    session_data jsonb NOT NULL,
    expires_at timestamp with time zone NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT webauthn_challenges_purpose_check CHECK ((purpose = ANY (ARRAY['register'::text, 'login'::text])))
);


--
-- Name: defis_quotidiens defis_quotidiens_pkey; Type: CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.defis_quotidiens
    ADD CONSTRAINT defis_quotidiens_pkey PRIMARY KEY (date_defi);


--
-- Name: email_tokens email_tokens_pkey; Type: CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.email_tokens
    ADD CONSTRAINT email_tokens_pkey PRIMARY KEY (id);


--
-- Name: refresh_tokens refresh_tokens_pkey; Type: CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.refresh_tokens
    ADD CONSTRAINT refresh_tokens_pkey PRIMARY KEY (id);


--
-- Name: rues rues_nom_key; Type: CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.rues
    ADD CONSTRAINT rues_nom_key UNIQUE (nom);


--
-- Name: rues rues_pkey; Type: CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.rues
    ADD CONSTRAINT rues_pkey PRIMARY KEY (id);


--
-- Name: storage_objects storage_objects_key_key; Type: CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.storage_objects
    ADD CONSTRAINT storage_objects_key_key UNIQUE (key);


--
-- Name: storage_objects storage_objects_pkey; Type: CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.storage_objects
    ADD CONSTRAINT storage_objects_pkey PRIMARY KEY (id);


--
-- Name: storage_shared_prefixes storage_shared_prefixes_pkey; Type: CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.storage_shared_prefixes
    ADD CONSTRAINT storage_shared_prefixes_pkey PRIMARY KEY (prefix);


--
-- Name: user_identities user_identities_pkey; Type: CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.user_identities
    ADD CONSTRAINT user_identities_pkey PRIMARY KEY (id);


--
-- Name: user_identities user_identities_provider_provider_user_id_key; Type: CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.user_identities
    ADD CONSTRAINT user_identities_provider_provider_user_id_key UNIQUE (provider, provider_user_id);


--
-- Name: user_passkey_credentials user_passkey_credentials_credential_id_key; Type: CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.user_passkey_credentials
    ADD CONSTRAINT user_passkey_credentials_credential_id_key UNIQUE (credential_id);


--
-- Name: user_passkey_credentials user_passkey_credentials_pkey; Type: CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.user_passkey_credentials
    ADD CONSTRAINT user_passkey_credentials_pkey PRIMARY KEY (id);


--
-- Name: users users_email_key; Type: CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.users
    ADD CONSTRAINT users_email_key UNIQUE (email);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: vault_secrets vault_secrets_name_key; Type: CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.vault_secrets
    ADD CONSTRAINT vault_secrets_name_key UNIQUE (name);


--
-- Name: vault_secrets vault_secrets_pkey; Type: CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.vault_secrets
    ADD CONSTRAINT vault_secrets_pkey PRIMARY KEY (id);


--
-- Name: webauthn_challenges webauthn_challenges_pkey; Type: CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.webauthn_challenges
    ADD CONSTRAINT webauthn_challenges_pkey PRIMARY KEY (id);


--
-- Name: idx_email_tokens_hash; Type: INDEX; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE INDEX idx_email_tokens_hash ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.email_tokens USING btree (token_hash);


--
-- Name: idx_email_tokens_user_type_expires; Type: INDEX; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE INDEX idx_email_tokens_user_type_expires ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.email_tokens USING btree (user_id, token_type, expires_at DESC);


--
-- Name: idx_refresh_tokens_token_hash; Type: INDEX; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE INDEX idx_refresh_tokens_token_hash ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.refresh_tokens USING btree (token_hash);


--
-- Name: idx_refresh_tokens_user_id; Type: INDEX; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE INDEX idx_refresh_tokens_user_id ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.refresh_tokens USING btree (user_id);


--
-- Name: idx_storage_objects_key_c; Type: INDEX; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE INDEX idx_storage_objects_key_c ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.storage_objects USING btree (key COLLATE "C");


--
-- Name: idx_user_identities_user_id; Type: INDEX; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE INDEX idx_user_identities_user_id ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.user_identities USING btree (user_id);


--
-- Name: idx_user_passkey_credentials_user_id; Type: INDEX; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE INDEX idx_user_passkey_credentials_user_id ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.user_passkey_credentials USING btree (user_id);


--
-- Name: idx_users_phone; Type: INDEX; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE UNIQUE INDEX idx_users_phone ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.users USING btree (phone) WHERE (phone IS NOT NULL);


--
-- Name: idx_users_provider; Type: INDEX; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE UNIQUE INDEX idx_users_provider ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.users USING btree (provider, provider_user_id) WHERE (provider_user_id IS NOT NULL);


--
-- Name: idx_webauthn_challenges_expires; Type: INDEX; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE INDEX idx_webauthn_challenges_expires ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.webauthn_challenges USING btree (expires_at);


--
-- Name: defis_quotidiens defis_quotidiens_rue_id_fkey; Type: FK CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.defis_quotidiens
    ADD CONSTRAINT defis_quotidiens_rue_id_fkey FOREIGN KEY (rue_id) REFERENCES tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.rues(id);


--
-- Name: email_tokens email_tokens_user_id_fkey; Type: FK CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.email_tokens
    ADD CONSTRAINT email_tokens_user_id_fkey FOREIGN KEY (user_id) REFERENCES tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.users(id) ON DELETE CASCADE;


--
-- Name: refresh_tokens refresh_tokens_user_id_fkey; Type: FK CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.refresh_tokens
    ADD CONSTRAINT refresh_tokens_user_id_fkey FOREIGN KEY (user_id) REFERENCES tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.users(id) ON DELETE CASCADE;


--
-- Name: storage_objects storage_objects_uploaded_by_fkey; Type: FK CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.storage_objects
    ADD CONSTRAINT storage_objects_uploaded_by_fkey FOREIGN KEY (uploaded_by) REFERENCES tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.users(id);


--
-- Name: user_identities user_identities_user_id_fkey; Type: FK CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.user_identities
    ADD CONSTRAINT user_identities_user_id_fkey FOREIGN KEY (user_id) REFERENCES tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.users(id) ON DELETE CASCADE;


--
-- Name: user_passkey_credentials user_passkey_credentials_user_id_fkey; Type: FK CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.user_passkey_credentials
    ADD CONSTRAINT user_passkey_credentials_user_id_fkey FOREIGN KEY (user_id) REFERENCES tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.users(id) ON DELETE CASCADE;


--
-- Name: webauthn_challenges webauthn_challenges_user_id_fkey; Type: FK CONSTRAINT; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE ONLY tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.webauthn_challenges
    ADD CONSTRAINT webauthn_challenges_user_id_fkey FOREIGN KEY (user_id) REFERENCES tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.users(id) ON DELETE CASCADE;


--
-- Name: defis_quotidiens; Type: ROW SECURITY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.defis_quotidiens ENABLE ROW LEVEL SECURITY;

--
-- Name: email_tokens; Type: ROW SECURITY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.email_tokens ENABLE ROW LEVEL SECURITY;

--
-- Name: email_tokens email_tokens_policy; Type: POLICY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE POLICY email_tokens_policy ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.email_tokens USING (public.is_internal_auth_path()) WITH CHECK (public.is_internal_auth_path());


--
-- Name: defis_quotidiens eurobase_service_role; Type: POLICY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE POLICY eurobase_service_role ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.defis_quotidiens USING (public.is_service_role()) WITH CHECK (public.is_service_role());


--
-- Name: rues eurobase_service_role; Type: POLICY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE POLICY eurobase_service_role ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.rues USING (public.is_service_role()) WITH CHECK (public.is_service_role());


--
-- Name: user_passkey_credentials passkey_delete; Type: POLICY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE POLICY passkey_delete ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.user_passkey_credentials FOR DELETE USING ((public.is_service_role() OR (user_id = public.current_end_user_id())));


--
-- Name: user_passkey_credentials passkey_insert; Type: POLICY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE POLICY passkey_insert ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.user_passkey_credentials FOR INSERT WITH CHECK (public.is_service_role());


--
-- Name: user_passkey_credentials passkey_select; Type: POLICY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE POLICY passkey_select ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.user_passkey_credentials FOR SELECT USING ((public.is_service_role() OR (user_id = public.current_end_user_id())));


--
-- Name: user_passkey_credentials passkey_update; Type: POLICY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE POLICY passkey_update ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.user_passkey_credentials FOR UPDATE USING (public.is_service_role()) WITH CHECK (public.is_service_role());


--
-- Name: refresh_tokens; Type: ROW SECURITY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.refresh_tokens ENABLE ROW LEVEL SECURITY;

--
-- Name: refresh_tokens refresh_tokens_policy; Type: POLICY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE POLICY refresh_tokens_policy ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.refresh_tokens USING (public.is_internal_auth_path()) WITH CHECK (public.is_internal_auth_path());


--
-- Name: rues; Type: ROW SECURITY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.rues ENABLE ROW LEVEL SECURITY;

--
-- Name: storage_shared_prefixes shared_prefixes_read; Type: POLICY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE POLICY shared_prefixes_read ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.storage_shared_prefixes FOR SELECT USING (true);


--
-- Name: storage_shared_prefixes shared_prefixes_write; Type: POLICY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE POLICY shared_prefixes_write ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.storage_shared_prefixes USING (public.is_service_role()) WITH CHECK (public.is_service_role());


--
-- Name: storage_objects storage_delete; Type: POLICY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE POLICY storage_delete ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.storage_objects FOR DELETE USING ((public.is_service_role() OR (uploaded_by = public.current_end_user_id())));


--
-- Name: storage_objects storage_insert; Type: POLICY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE POLICY storage_insert ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.storage_objects FOR INSERT WITH CHECK ((public.is_service_role() OR ((uploaded_by = public.current_end_user_id()) AND (NOT (EXISTS ( SELECT 1
   FROM tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.storage_shared_prefixes s
  WHERE starts_with(storage_objects.key, s.prefix)))))));


--
-- Name: storage_objects; Type: ROW SECURITY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.storage_objects ENABLE ROW LEVEL SECURITY;

--
-- Name: storage_objects storage_read; Type: POLICY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE POLICY storage_read ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.storage_objects FOR SELECT USING ((public.is_service_role() OR (uploaded_by = public.current_end_user_id()) OR ((uploaded_by IS NULL) AND ("left"(key, 8) <> 'exports/'::text) AND (EXISTS ( SELECT 1
   FROM tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.storage_shared_prefixes s
  WHERE (starts_with(storage_objects.key, s.prefix) AND ((s.visibility = 'public'::text) OR (public.current_end_user_id() IS NOT NULL))))))));


--
-- Name: storage_shared_prefixes; Type: ROW SECURITY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.storage_shared_prefixes ENABLE ROW LEVEL SECURITY;

--
-- Name: storage_objects storage_update; Type: POLICY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE POLICY storage_update ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.storage_objects FOR UPDATE USING ((public.is_service_role() OR (uploaded_by = public.current_end_user_id()))) WITH CHECK ((public.is_service_role() OR ((uploaded_by = public.current_end_user_id()) AND (NOT (EXISTS ( SELECT 1
   FROM tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.storage_shared_prefixes s
  WHERE starts_with(storage_objects.key, s.prefix)))))));


--
-- Name: user_identities; Type: ROW SECURITY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.user_identities ENABLE ROW LEVEL SECURITY;

--
-- Name: user_identities user_identities_policy; Type: POLICY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE POLICY user_identities_policy ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.user_identities USING ((public.is_service_role() OR (user_id = public.current_end_user_id()))) WITH CHECK ((public.is_service_role() OR (user_id = public.current_end_user_id())));


--
-- Name: user_passkey_credentials; Type: ROW SECURITY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.user_passkey_credentials ENABLE ROW LEVEL SECURITY;

--
-- Name: users user_self_access; Type: POLICY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE POLICY user_self_access ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.users USING ((public.is_service_role() OR (id = public.current_end_user_id()))) WITH CHECK ((public.is_service_role() OR (id = public.current_end_user_id())));


--
-- Name: users; Type: ROW SECURITY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.users ENABLE ROW LEVEL SECURITY;

--
-- Name: vault_secrets; Type: ROW SECURITY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.vault_secrets ENABLE ROW LEVEL SECURITY;

--
-- Name: vault_secrets vault_secrets_policy; Type: POLICY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE POLICY vault_secrets_policy ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.vault_secrets USING (public.is_internal_auth_path()) WITH CHECK (public.is_internal_auth_path());


--
-- Name: webauthn_challenges; Type: ROW SECURITY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

ALTER TABLE tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.webauthn_challenges ENABLE ROW LEVEL SECURITY;

--
-- Name: webauthn_challenges webauthn_challenges_policy; Type: POLICY; Schema: tenant_c09668b6_95d4_463c_a2e8_5585fe0028af; Owner: -
--

CREATE POLICY webauthn_challenges_policy ON tenant_c09668b6_95d4_463c_a2e8_5585fe0028af.webauthn_challenges USING (public.is_service_role()) WITH CHECK (public.is_service_role());


--
-- PostgreSQL database dump complete
--

\unrestrict lqiPGm20IUtXydqz58afQCIgsc9SUFtTgdhrZLFdeSwNaq95zSmyIRieSm3bmFu

