# TritonOBD 4N15

Aplicativo Android/Flutter OBD2 via **ELM327 Bluetooth Clássico (SPP)** projetado e otimizado para a **Mitsubishi L200 Triton 2.4 Turbo Diesel 2019 (motor 4N15, câmbio automático)**.

## Como baixar o APK no celular
1. Acesse a aba **[Releases](../../releases)** deste repositório.
2. Baixe o arquivo **`app-release.apk`**.
3. Abra no Android e permita a instalação de fontes desconhecidas.

## Funcionalidades
- **Painel Motor 4N15**: RPM, Turbo Boost (`bar`/`PSI` descontando pressão barométrica), Pressão do Rail Diesel (`0123`), Arrefecimento (`ECT`), Admissão (`IAT`/`MAP`), EGR (`012C`), Fluxo MAF (`0110`), Borboleta (`0111`) e Voltagem da bateria/alternador (`0142` / `ATRV`).
- **Câmbio Automático**: Indicador de marcha (`P/N`, `1`–`5`), status **TCC Lock-up**, relação `RPM/km/h`, temperatura **ATF** com perfis TCM Mitsubishi (`7E1/2102`, `7E0/2122` etc.) e exibição da resposta bruta.
- **Diagnóstico DTC (PT-BR)**: Leitura (`03` e `07`) e apagamento (`04` com confirmação) com base offline em português de falhas comuns da Triton 4N15.
- **Alertas Sonoros**: Avisos configuráveis de ATF, arrefecimento, boost e bateria baixa usando `ToneGenerator` nativo.
- **Log de Viagem CSV**: Gravação de amostras com picos de viagem e compartilhamento direto pelo Android.
- **Modo Simulação & Terminal Raw**: Simule a L200 2019 sem estar na caminhonete e envie comandos diretos (`ATSH 7E1`, `2102`, `ATRV`, etc.).

## Como parear o ELM327
1. Plugue o dongle ELM327 na porta OBD2 da L200 Triton e ligue a ignição (`ON`) ou dê a partida.
2. Pareie o dongle nas configurações Bluetooth do Android (normalmente `OBDII` / `ELM327`, senha `1234` ou `0000`).
3. Abra o **TritonOBD 4N15** → aba **ELM327** → **Buscar Pareados** → **Conectar**.
