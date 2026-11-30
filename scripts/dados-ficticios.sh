#!/usr/bin/env bash
# Prepara dados FICTÍCIOS para as capturas de tela do CI (nenhum dado real de paciente).
set -euo pipefail
cd "$(dirname "$0")/.."
PASTA="$HOME/Library/Application Support/GeradorDocumentos"
mkdir -p "$PASTA/Modelos"
cp Exemplos/Atestado-Exemplo.docx "$PASTA/Modelos/atestado-exemplo.docx"
LOCAL=11111111-1111-1111-1111-111111111111
MODELO=22222222-2222-2222-2222-222222222222
cat > "$PASTA/dados.json" <<JSON
{
  "locais": [{"id": "$LOCAL", "nome": "CLINICA EXEMPLO", "cidade": "Cidade Exemplo", "tipos": ["Atestados", "Receitas"]}],
  "pacientes": [
    {"id": "33333333-3333-3333-3333-333333333331", "nome": "ANA EXEMPLO DA SILVA", "cpf": "000.000.000-00", "localID": "$LOCAL"},
    {"id": "33333333-3333-3333-3333-333333333332", "nome": "BRUNO FICTICIO SOUZA", "localID": "$LOCAL"}
  ],
  "modelos": [{"id": "$MODELO", "nome": "atestado medico", "arquivo": "atestado-exemplo.docx",
               "campos": ["NOME_PACIENTE", "TURNO", "DIAS", "CID"], "categoria": "Atestados", "localID": "$LOCAL"}],
  "favoritosPorLocal": {"$LOCAL": ["atestado medico"]}
}
JSON
D=com.silviomonteiro.GeradorDocumentos
defaults write $D localSelecionado "$LOCAL"
defaults write $D modeloSelecionado "$MODELO"
defaults write $D subpastaSelecionada "Atestados"
