-- =============================================================
--  MES RÉVISIONS : comptes et progression (Supabase)
--  À coller en entier dans Supabase → SQL Editor → Run.
--  Relançable sans risque : il ne touche ni aux comptes ni aux progressions.
--  Le dépôt est public : aucun secret ici. Le site n'utilise que la
--  clé publique et ne passe que par les fonctions plus bas.
-- =============================================================

create extension if not exists pgcrypto with schema extensions;

-- Comptes : l'identifiant et l'empreinte du mot de passe (bcrypt), jamais le mot de passe lui-même
create table if not exists public.rev_comptes (
  id            uuid primary key default gen_random_uuid(),
  identifiant   text not null unique check (identifiant ~ '^[a-z0-9._-]{3,30}$'),
  mdp_hash      text not null,
  cree_le       timestamptz not null default now(),
  essais        int not null default 0,      -- mots de passe ratés depuis essais_depuis
  essais_depuis timestamptz,
  bloque_jusqua timestamptz                  -- 10 essais ratés en 15 minutes : compte bloqué 15 minutes
);

-- Sessions : le navigateur garde un jeton, la base n'en garde que l'empreinte
create table if not exists public.rev_sessions (
  jeton_hash text primary key,
  compte     uuid not null references public.rev_comptes (id) on delete cascade,
  cree_le    timestamptz not null default now(),
  vu_le      timestamptz not null default now()
);
create index if not exists rev_sessions_par_compte on public.rev_sessions (compte, vu_le desc);

-- Progression : tout l'état du site (XP, réponses, cabinet, animal…), compressé par le navigateur
create table if not exists public.rev_progression (
  compte  uuid primary key references public.rev_comptes (id) on delete cascade,
  donnees text not null default '',
  version bigint not null default 0,         -- +1 à chaque sauvegarde : repère deux appareils qui écrivent en même temps
  maj_le  timestamptz not null default now()
);

-- Réveil : la tâche GitHub « Garder la base éveillée » écrit ici chaque jour,
-- pour que Supabase ne mette pas le projet gratuit en pause (une semaine sans activité)
create table if not exists public.rev_reveil (
  id      int primary key default 1 check (id = 1),
  dernier timestamptz not null default now(),
  nb      bigint not null default 0
);
insert into public.rev_reveil (id) values (1) on conflict (id) do nothing;

-- Sécurité : personne ne lit ni n'écrit les tables directement
alter table public.rev_comptes     enable row level security;
alter table public.rev_sessions    enable row level security;
alter table public.rev_progression enable row level security;
alter table public.rev_reveil      enable row level security;
revoke all on table public.rev_comptes, public.rev_sessions, public.rev_progression, public.rev_reveil
  from anon, authenticated;

-- =============================================================
--  Outils internes (non appelables depuis le site)
-- =============================================================

create or replace function public.rev_empreinte(p text)
returns text language sql immutable set search_path = ''
as $$
  select encode(sha256(convert_to(coalesce(p, ''), 'UTF8')), 'hex');
$$;

-- Ouvre une session et renvoie le jeton (la base n'en garde que l'empreinte).
-- 10 sessions au plus par compte ; une session sans visite depuis 180 jours disparaît.
create or replace function public.rev_ouvrir_session(p_compte uuid)
returns text language plpgsql volatile security definer set search_path = ''
as $$
declare
  v_jeton text := encode(extensions.gen_random_bytes(32), 'hex');
begin
  insert into public.rev_sessions (jeton_hash, compte) values (public.rev_empreinte(v_jeton), p_compte);
  delete from public.rev_sessions s
    where s.compte = p_compte
      and s.jeton_hash not in (select x.jeton_hash from public.rev_sessions x
                               where x.compte = p_compte order by x.vu_le desc, x.cree_le desc limit 10);
  delete from public.rev_sessions where vu_le < now() - interval '180 days';
  return v_jeton;
end $$;

-- Compte lié à un jeton, ou null si la session n'existe pas (ou plus)
create or replace function public.rev_compte_du_jeton(p_jeton text)
returns uuid language plpgsql volatile security definer set search_path = ''
as $$
declare
  v_hash   text := public.rev_empreinte(p_jeton);
  v_compte uuid;
  v_vu     timestamptz;
begin
  if coalesce(p_jeton, '') = '' then
    return null;
  end if;
  select compte, vu_le into v_compte, v_vu from public.rev_sessions where jeton_hash = v_hash;
  if v_compte is not null and v_vu < now() - interval '1 hour' then
    update public.rev_sessions set vu_le = now() where jeton_hash = v_hash;
  end if;
  return v_compte;
end $$;

-- Note un mot de passe raté (10 en 15 minutes : blocage de 15 minutes) et fait patienter
create or replace function public.rev_note_echec(p_compte uuid)
returns void language plpgsql volatile security definer set search_path = ''
as $$
begin
  update public.rev_comptes set
    essais        = case when essais_depuis is null or essais_depuis < now() - interval '15 minutes' then 1 else essais + 1 end,
    essais_depuis = case when essais_depuis is null or essais_depuis < now() - interval '15 minutes' then now() else essais_depuis end
  where id = p_compte;
  update public.rev_comptes set essais = 0, essais_depuis = null, bloque_jusqua = now() + interval '15 minutes'
  where id = p_compte and essais >= 10;
  perform pg_sleep(0.8);
end $$;

-- Mot de passe oublié : à lancer dans le SQL Editor (jamais depuis le site)
--   select public.rev_nouveau_mdp('identifiant', 'nouveau-mot-de-passe');
create or replace function public.rev_nouveau_mdp(p_identifiant text, p_nouveau text)
returns text language plpgsql volatile security definer set search_path = ''
as $$
declare
  v_compte uuid;
begin
  if length(coalesce(p_nouveau, '')) < 6 or octet_length(p_nouveau) > 72 then
    raise exception 'Choisis un mot de passe de 6 à 72 caractères.';
  end if;
  update public.rev_comptes
    set mdp_hash = extensions.crypt(p_nouveau, extensions.gen_salt('bf', 10)),
        essais = 0, essais_depuis = null, bloque_jusqua = null
    where identifiant = lower(btrim(coalesce(p_identifiant, '')))
    returning id into v_compte;
  if v_compte is null then
    raise exception 'Identifiant inconnu.';
  end if;
  delete from public.rev_sessions where compte = v_compte;
  return 'Mot de passe changé. Les appareils connectés devront se reconnecter.';
end $$;

-- =============================================================
--  Fonctions appelées par le site
--  Elles renvoient {"erreur": "…"} au lieu de lever une erreur, pour que
--  les essais ratés restent notés.
-- =============================================================

create or replace function public.rev_creer_compte(p_identifiant text, p_mdp text)
returns jsonb language plpgsql volatile security definer set search_path = ''
as $$
declare
  v_id     text := lower(btrim(coalesce(p_identifiant, '')));
  v_compte uuid;
begin
  if v_id !~ '^[a-z0-9._-]{3,30}$' then
    return jsonb_build_object('erreur', 'identifiant');
  end if;
  if length(coalesce(p_mdp, '')) < 6 or octet_length(p_mdp) > 72 then
    return jsonb_build_object('erreur', 'mdp');
  end if;
  if (select count(*) from public.rev_comptes where cree_le > now() - interval '1 hour') >= 20 then
    return jsonb_build_object('erreur', 'trop');
  end if;
  insert into public.rev_comptes (identifiant, mdp_hash)
    values (v_id, extensions.crypt(p_mdp, extensions.gen_salt('bf', 10)))
    on conflict (identifiant) do nothing
    returning id into v_compte;
  if v_compte is null then
    return jsonb_build_object('erreur', 'pris');
  end if;
  insert into public.rev_progression (compte) values (v_compte) on conflict (compte) do nothing;
  return jsonb_build_object('jeton', public.rev_ouvrir_session(v_compte), 'identifiant', v_id,
                            'version', 0, 'donnees', '');
end $$;

create or replace function public.rev_connexion(p_identifiant text, p_mdp text)
returns jsonb language plpgsql volatile security definer set search_path = ''
as $$
declare
  v_id text := lower(btrim(coalesce(p_identifiant, '')));
  c    public.rev_comptes;
  p    public.rev_progression;
begin
  select * into c from public.rev_comptes where identifiant = v_id for update;
  if c.id is null then
    perform pg_sleep(0.8);
    return jsonb_build_object('erreur', 'identifiants');
  end if;
  if c.bloque_jusqua > now() then
    return jsonb_build_object('erreur', 'bloque', 'minutes', ceil(extract(epoch from c.bloque_jusqua - now()) / 60));
  end if;
  if c.mdp_hash is distinct from extensions.crypt(coalesce(p_mdp, ''), c.mdp_hash) then
    perform public.rev_note_echec(c.id);
    return jsonb_build_object('erreur', 'identifiants');
  end if;
  update public.rev_comptes set essais = 0, essais_depuis = null, bloque_jusqua = null where id = c.id;
  select * into p from public.rev_progression where compte = c.id;
  return jsonb_build_object('jeton', public.rev_ouvrir_session(c.id), 'identifiant', c.identifiant,
                            'version', coalesce(p.version, 0), 'donnees', coalesce(p.donnees, ''),
                            'maj_le', floor(extract(epoch from coalesce(p.maj_le, now())) * 1000));
end $$;

-- Progression du compte ; si le site a déjà cette version, les données ne sont pas renvoyées
create or replace function public.rev_charger(p_jeton text, p_version bigint default -1)
returns jsonb language plpgsql volatile security definer set search_path = ''
as $$
declare
  v_compte uuid := public.rev_compte_du_jeton(p_jeton);
  p        public.rev_progression;
begin
  if v_compte is null then
    return jsonb_build_object('erreur', 'session');
  end if;
  select * into p from public.rev_progression where compte = v_compte;
  return jsonb_build_object(
    'identifiant', (select identifiant from public.rev_comptes where id = v_compte),
    'version', coalesce(p.version, 0),
    'maj_le', floor(extract(epoch from coalesce(p.maj_le, now())) * 1000),
    'donnees', case when coalesce(p.version, 0) = p_version then null else coalesce(p.donnees, '') end);
end $$;

-- Enregistre la progression si personne n'a écrit depuis la version connue du site ;
-- sinon renvoie {"conflit": true} et le site décide quelle progression garder.
create or replace function public.rev_sauver(p_jeton text, p_donnees text, p_version bigint)
returns jsonb language plpgsql volatile security definer set search_path = ''
as $$
declare
  v_compte  uuid := public.rev_compte_du_jeton(p_jeton);
  v_version bigint;
  v_maj     timestamptz;
begin
  if v_compte is null then
    return jsonb_build_object('erreur', 'session');
  end if;
  if p_donnees is null or length(p_donnees) > 5000000 then
    return jsonb_build_object('erreur', 'taille');
  end if;
  insert into public.rev_progression (compte) values (v_compte) on conflict (compte) do nothing;
  update public.rev_progression
    set donnees = p_donnees, version = version + 1, maj_le = now()
    where compte = v_compte and version = p_version
    returning version, maj_le into v_version, v_maj;
  if v_version is null then
    select version, maj_le into v_version, v_maj from public.rev_progression where compte = v_compte;
    return jsonb_build_object('conflit', true, 'version', v_version, 'maj_le', floor(extract(epoch from v_maj) * 1000));
  end if;
  return jsonb_build_object('ok', true, 'version', v_version, 'maj_le', floor(extract(epoch from v_maj) * 1000));
end $$;

create or replace function public.rev_deconnexion(p_jeton text)
returns jsonb language plpgsql volatile security definer set search_path = ''
as $$
begin
  delete from public.rev_sessions where jeton_hash = public.rev_empreinte(p_jeton);
  return jsonb_build_object('ok', true);
end $$;

-- Nouveau mot de passe : les autres appareils connectés sont déconnectés
create or replace function public.rev_changer_mdp(p_jeton text, p_ancien text, p_nouveau text)
returns jsonb language plpgsql volatile security definer set search_path = ''
as $$
declare
  v_compte uuid := public.rev_compte_du_jeton(p_jeton);
  c        public.rev_comptes;
begin
  if v_compte is null then
    return jsonb_build_object('erreur', 'session');
  end if;
  select * into c from public.rev_comptes where id = v_compte for update;
  if c.bloque_jusqua > now() then
    return jsonb_build_object('erreur', 'bloque', 'minutes', ceil(extract(epoch from c.bloque_jusqua - now()) / 60));
  end if;
  if c.mdp_hash is distinct from extensions.crypt(coalesce(p_ancien, ''), c.mdp_hash) then
    perform public.rev_note_echec(c.id);
    return jsonb_build_object('erreur', 'ancien');
  end if;
  if length(coalesce(p_nouveau, '')) < 6 or octet_length(p_nouveau) > 72 then
    return jsonb_build_object('erreur', 'mdp');
  end if;
  update public.rev_comptes
    set mdp_hash = extensions.crypt(p_nouveau, extensions.gen_salt('bf', 10)), essais = 0, essais_depuis = null
    where id = v_compte;
  delete from public.rev_sessions where compte = v_compte and jeton_hash <> public.rev_empreinte(p_jeton);
  return jsonb_build_object('ok', true);
end $$;

-- Réveil quotidien (une écriture au plus par minute)
create or replace function public.rev_reveil()
returns jsonb language plpgsql volatile security definer set search_path = ''
as $$
declare
  r public.rev_reveil;
begin
  insert into public.rev_reveil as v (id, dernier, nb) values (1, now(), 1)
    on conflict (id) do update set dernier = now(), nb = v.nb + 1
    where v.dernier < now() - interval '1 minute';
  select * into r from public.rev_reveil where id = 1;
  return jsonb_build_object('ok', true, 'dernier', floor(extract(epoch from r.dernier) * 1000), 'nb', r.nb);
end $$;

-- L'ancienne tâche du dépôt Seimei-examen appelle reveil_base() : tant qu'elle vise ce projet,
-- elle réveille cette base au lieu d'échouer chaque matin.
create or replace function public.reveil_base()
returns jsonb language sql volatile security definer set search_path = ''
as $$
  select public.rev_reveil();
$$;

-- =============================================================
--  Droits : le site (rôle anon) n'appelle que les fonctions publiques
-- =============================================================
revoke execute on function
  public.rev_empreinte(text), public.rev_ouvrir_session(uuid), public.rev_compte_du_jeton(text),
  public.rev_note_echec(uuid), public.rev_nouveau_mdp(text, text)
  from public, anon, authenticated;

grant execute on function
  public.rev_creer_compte(text, text), public.rev_connexion(text, text), public.rev_charger(text, bigint),
  public.rev_sauver(text, text, bigint), public.rev_deconnexion(text), public.rev_changer_mdp(text, text, text),
  public.rev_reveil(), public.reveil_base()
  to anon, authenticated;

notify pgrst, 'reload schema';
