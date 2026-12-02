insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values
 ('photos','photos',false,2097152,array['image/jpeg','image/png','image/webp']),
 ('signatures','signatures',false,262144,array['image/png'])
on conflict (id) do nothing;
create policy "fotos: membros leem" on storage.objects for select to authenticated using (bucket_id='photos' and app.is_member(app.try_uuid((storage.foldername(name))[1])));
create policy "fotos: membros enviam" on storage.objects for insert to authenticated with check (bucket_id='photos' and app.is_member(app.try_uuid((storage.foldername(name))[1])));
create policy "fotos: autor remove" on storage.objects for delete to authenticated using (bucket_id='photos' and owner_id=auth.uid()::text and app.is_member(app.try_uuid((storage.foldername(name))[1])));
create policy "assinaturas: membros leem" on storage.objects for select to authenticated using (bucket_id='signatures' and app.is_member(app.try_uuid((storage.foldername(name))[1])));
create policy "assinaturas: membros enviam" on storage.objects for insert to authenticated with check (bucket_id='signatures' and app.is_member(app.try_uuid((storage.foldername(name))[1])));
