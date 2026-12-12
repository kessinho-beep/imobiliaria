-- Apaga os dados de exemplo (todos têm identificador que começa com ded0ded0).
-- Rode no Supabase: SQL Editor > cole este arquivo > Run.
-- Seus dados reais não são afetados. A numeração de recibos, contratos e imóveis volta ao início.
delete from public.os_eventos where os_id::text like 'ded0ded0%';
delete from public.repasse_descontos where repasse_id in (select id from public.repasses where contrato_id::text like 'ded0ded0%');
delete from public.descontos_repasse where contrato_id::text like 'ded0ded0%';
delete from public.repasses where contrato_id::text like 'ded0ded0%';
delete from public.os_itens where os_id::text like 'ded0ded0%';
delete from public.ordens_servico where id::text like 'ded0ded0%';
delete from public.cobrancas where contrato_id::text like 'ded0ded0%';
delete from public.contratos_locacao where id::text like 'ded0ded0%';
delete from public.pessoas where id::text like 'ded0ded0%';
delete from public.leads where id::text like 'ded0ded0%';
delete from public.processos where id::text like 'ded0ded0%';
delete from public.imoveis where id::text like 'ded0ded0%';
delete from public.corretores where id::text like 'ded0ded0%';
delete from public.perfil_imobiliaria where nome like '%(exemplo)';
-- Só reinicia a numeração se não sobrou nenhum registro real:
select case when (select count(*) from public.cobrancas) = 0 and (select count(*) from public.contratos_locacao) = 0 and (select count(*) from public.ordens_servico) = 0 and (select count(*) from public.imoveis) = 0
  then 'Banco limpo. Para reiniciar a numeração, rode os comandos alter sequence do README.' else 'Dados de exemplo apagados. Restam dados reais.' end as resultado;
