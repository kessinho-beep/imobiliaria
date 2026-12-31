# Migração de arquivos — revisão

Os arquivos enviados pelo usuário foram colocados em uma branch isolada antes de qualquer alteração na `main`.

- `public/index.html`: versão enviada em `uploads/87645a79-e1a8-4263-b036-a69c02d692f4-index.html`.
- `public/config.js`: versão enviada em `uploads/a21a7db1-6945-4798-9217-c505b4b5ed70-config.js`.
- `public/diagnostico.html`: versão enviada em `uploads/9209ad97-2b78-4ca9-8810-c148cb334968-diagnostico.html`.
- `vercel.json`: versão enviada em `uploads/vercel.json`.

A página enviada faz referência a fontes em `fonts/`, que não foram enviadas nesta rodada. Enquanto elas não forem adicionadas, a página usa fontes alternativas do sistema.

O README enviado é equivalente ao da `main` e por isso não foi copiado novamente.
