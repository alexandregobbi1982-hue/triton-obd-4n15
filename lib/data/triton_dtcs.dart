import '../models/telemetry.dart';

class TritonDtcInfo {
  final String title;
  final String description;
  final String tip;

  const TritonDtcInfo({
    required this.title,
    required this.description,
    required this.tip,
  });
}

/// Base em português dos códigos de falha (DTC) mais comuns da
/// Mitsubishi L200 Triton 2.4 Turbo Diesel 4N15 e câmbio automático.
class TritonDtcDatabase {
  static const Map<String, TritonDtcInfo> _known = {
    // Sistema de combustível / Common Rail Diesel
    'P0087': TritonDtcInfo(
      title: 'Pressão do rail muito baixa',
      description: 'A pressão no tubo distribuidor de diesel ficou abaixo do valor desejado pela ECU.',
      tip: 'Verifique filtro de diesel saturado, entrada de ar, válvula SCV ou bicos injetores com retorno alto.',
    ),
    'P0088': TritonDtcInfo(
      title: 'Pressão do rail muito alta',
      description: 'Pico de pressão excessiva no sistema Common Rail.',
      tip: 'Inspecione a válvula reguladora SCV na bomba de alta e o sensor de pressão do rail.',
    ),
    'P0093': TritonDtcInfo(
      title: 'Vazamento no sistema de combustível',
      description: 'Detectada queda compatível com vazamento grande no circuito de alta pressão.',
      tip: 'Pare com segurança e verifique visualmente conexões, retorno dos injetores e bomba de alta.',
    ),
    'P0193': TritonDtcInfo(
      title: 'Sensor de pressão do rail (sinal alto)',
      description: 'Sinal elétrico acima do normal no sensor do rail.',
      tip: 'Cheque chicote, conector oxidado e alimentação 5 V do sensor.',
    ),
    'P1272': TritonDtcInfo(
      title: 'Válvula de alívio do rail aberta',
      description: 'Código específico Mitsubishi indicando acionamento da válvula limitadora de pressão.',
      tip: 'Acompanhe a pressão do rail no painel e faça inspeção da bomba e válvula reguladora.',
    ),
    'P1274': TritonDtcInfo(
      title: 'Bomba de alta pressão / controle de fluxo',
      description: 'Desvio de controle de pressão de combustível no motor diesel.',
      tip: 'Verifique filtro de combustível, diesel de baixa qualidade e válvula SCV.',
    ),

    // Turbo / Admissão / MAF / MAP
    'P0101': TritonDtcInfo(
      title: 'Faixa/desempenho do sensor MAF',
      description: 'Fluxo de ar medido fora do esperado para o motor 4N15.',
      tip: 'Limpe o sensor MAF com spray apropriado, verifique filtro de ar e mangueiras de admissão.',
    ),
    'P0106': TritonDtcInfo(
      title: 'Sensor MAP / pressão do coletor',
      description: 'Leitura de pressão de admissão incoerente com a pressão barométrica.',
      tip: 'Confira mangueira/intercooler e sujeira de carbonização no sensor MAP.',
    ),
    'P0113': TritonDtcInfo(
      title: 'Sensor IAT (temp. admissão) alto',
      description: 'Sinal aberto ou circuito alto no sensor de temperatura do ar admitido.',
      tip: 'Verifique o conector do sensor IAT/MAF após o filtro de ar.',
    ),
    'P0118': TritonDtcInfo(
      title: 'Sensor ECT (temp. água) alto',
      description: 'Circuito aberto ou resistência anormal no sensor de temperatura do líquido de arrefecimento.',
      tip: 'Cheque nível do líquido, conector do sensor e leitura de temperatura no painel.',
    ),
    'P0234': TritonDtcInfo(
      title: 'Sobrepressão no turbo (Overboost)',
      description: 'A pressão da turbina excedeu o limite seguro da ECU.',
      tip: 'Verifique geometria variável (VGT) travada, atuador/solenoide e mangueiras de vácuo.',
    ),
    'P0299': TritonDtcInfo(
      title: 'Baixa pressão no turbo (Underboost)',
      description: 'Pressão do turbo abaixo da meta sob carga.',
      tip: 'Procure vazamento nas mangueiras do intercooler (problema clássico na Triton), abraçadeiras soltas ou intercooler trincado.',
    ),
    'P2263': TritonDtcInfo(
      title: 'Desempenho do sistema de turbo/VGT',
      description: 'Resposta lenta ou incorreta do atuador de geometria variável do turbo.',
      tip: 'Verifique carbonização nas palhetas, atuador elétrico e dutos de admissão.',
    ),
    'P2563': TritonDtcInfo(
      title: 'Sensor de posição da geometria do turbo',
      description: 'Sinal fora de faixa do sensor de posição do atuador VGT.',
      tip: 'Teste o curso do atuador e inspecione o chicote próximo à turbina.',
    ),

    // EGR
    'P0401': TritonDtcInfo(
      title: 'Fluxo EGR insuficiente',
      description: 'Recirculação de gases de escape abaixo do esperado.',
      tip: 'Muito comum por acúmulo de fuligem na válvula EGR e coletor de admissão do 4N15.',
    ),
    'P0404': TritonDtcInfo(
      title: 'Válvula EGR — faixa/desempenho',
      description: 'Abertura real da válvula EGR não acompanha o comando da ECU.',
      tip: 'Faça limpeza da válvula EGR e teste de acionamento em oficina.',
    ),
    'P0405': TritonDtcInfo(
      title: 'Sensor de posição EGR baixo',
      description: 'Curto à massa ou sinal baixo no sensor da válvula EGR.',
      tip: 'Verifique chicote e conector da válvula EGR.',
    ),

    // DPF / Escape (mesmo se não for foco, útil caso apareça no scanner)
    'P1901': TritonDtcInfo(
      title: 'Falha no sistema DPF / sensor diferencial',
      description: 'Diferença de pressão do filtro de partículas fora do padrão.',
      tip: 'Cheque mangueiras do sensor diferencial do DPF.',
    ),
    'P2002': TritonDtcInfo(
      title: 'Eficiência do DPF abaixo do limite',
      description: 'Filtro de partículas com saturação ou falha de regeneração.',
      tip: 'Evite trajetos curtos seguidos e verifique óleo contaminado/nível.',
    ),
    'P2452': TritonDtcInfo(
      title: 'Circuito do sensor de pressão DPF',
      description: 'Leitura anormal do sensor diferencial de escape.',
      tip: 'Inspecione conector e tubos de borracha/metal do sensor.',
    ),
    'P2463': TritonDtcInfo(
      title: 'Acúmulo excessivo de fuligem no DPF',
      description: 'Nível de fuligem elevado exigindo regeneração forçada/limpeza.',
      tip: 'Procure oficina para diagnóstico de DPF e bicos injetores.',
    ),

    // Câmbio Automático (TCM)
    'P0700': TritonDtcInfo(
      title: 'Solicitação de luz de anomalia pelo TCM',
      description: 'O módulo do câmbio automático gravou uma falha interna.',
      tip: 'Leia os códigos específicos do câmbio e monitore a temperatura ATF.',
    ),
    'P0710': TritonDtcInfo(
      title: 'Circuito do sensor de temp. do câmbio (ATF)',
      description: 'Falha elétrica no sensor de temperatura do fluido ATF.',
      tip: 'Verifique conector inferior do câmbio e fiação exposta a lama/água.',
    ),
    'P0711': TritonDtcInfo(
      title: 'Desempenho do sensor de temp. ATF',
      description: 'Leitura do fluido do câmbio variando de forma inconsistente.',
      tip: 'Confira nível, estado do óleo ATF e chicote do sensor.',
    ),
    'P0715': TritonDtcInfo(
      title: 'Sensor de rotação de entrada do câmbio',
      description: 'Sinal de rotação da turbina/entrada ausente ou instável.',
      tip: 'Inspecione sensor de velocidade e conector externo do câmbio.',
    ),
    'P0720': TritonDtcInfo(
      title: 'Sensor de rotação de saída do câmbio',
      description: 'Falha na leitura de velocidade de saída da transmissão.',
      tip: 'Cheque sensor de saída e chicote na caixa automática.',
    ),
    'P0741': TritonDtcInfo(
      title: 'Desempenho / travamento do conversor (Lock-up)',
      description: 'O conversor de torque não está acoplando o lock-up corretamente.',
      tip: 'Monitore o indicador de Lock-up e temperatura ATF; óleo degradado ou solenoide TCC podem causar.',
    ),
    'P0743': TritonDtcInfo(
      title: 'Circuito do solenoide de Lock-up (TCC)',
      description: 'Falha elétrica no solenoide que controla o acoplamento do conversor.',
      tip: 'Verifique chicote e teste de resistência do solenoide TCC.',
    ),

    // Velocidade / Comunicação
    'P0500': TritonDtcInfo(
      title: 'Sensor de velocidade do veículo (VSS)',
      description: 'Sinal de velocidade ausente ou inválido.',
      tip: 'Cheque sensores de roda ABS e sinal para o painel/ECU.',
    ),
    'P0600': TritonDtcInfo(
      title: 'Falha de comunicação serial/CAN',
      description: 'Perda intermitente de comunicação entre módulos.',
      tip: 'Verifique tensão da bateria e aterramento; clones ELM327 com mau contato também podem gerar ruído.',
    ),
  };

  static DtcEntry lookup(String rawCode, {bool isPending = false}) {
    final code = rawCode.trim().toUpperCase();
    final info = _known[code];
    if (info != null) {
      return DtcEntry(
        code: code,
        isPending: isPending,
        title: info.title,
        description: info.description,
        tip: info.tip,
        isKnownTriton: true,
      );
    }

    final prefix = code.isNotEmpty ? code[0] : 'P';
    final category = switch (prefix) {
      'P' => 'Motor / Transmissão (Powertrain)',
      'C' => 'Chassi / ABS / Tração',
      'B' => 'Carroceria / Conforto',
      'U' => 'Rede CAN / Comunicação',
      _ => 'Código OBD2',
    };

    return DtcEntry(
      code: code,
      isPending: isPending,
      title: '$category — $code',
      description: 'Código não detalhado na base rápida offline da Triton 4N15.',
      tip: 'Use a busca técnica ou scanner completo Mitsubishi MUT-III para confirmar a descrição exata.',
      isKnownTriton: false,
    );
  }
}
