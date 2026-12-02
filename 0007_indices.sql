create index if not exists access_requests_tenant_idx on public.access_requests(tenant_id);
create index if not exists access_requests_user_idx on public.access_requests(user_id);
create index if not exists audit_signature_idx on public.audit_log(signature_id);
create index if not exists records_entity_idx on public.records(entity);
create index if not exists records_clinical_tenant_idx on public.records_clinical(tenant_id);
create index if not exists records_created_by_idx on public.records(tenant_id, created_by);
