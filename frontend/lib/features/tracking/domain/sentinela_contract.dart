/// Contrato Sentinela GPS — versão canônica exibida no app e usada para hash de aceite.
class SentinelaContract {
  SentinelaContract._();

  static const String version = '1.1.0';
  static const String lastUpdated = '30 de agosto de 2026';

  static const String companyLegalName = 'FGA SOLUÇÕES TECNOLÓGICAS LTDA.';
  static const String companyTradeName = 'SENTINELA GPS';
  /// Preencha com o CNPJ oficial da contratada quando disponível.
  static const String companyCnpj = '';
  static const String companyAddress = 'Fortaleza, Estado do Ceará, Brasil';
  static const String supportEmail = 'suporte@fgaos.com.br';
  static const String privacyEmail = 'privacidade@fgaos.com.br';
  static const String companyWebsite = 'https://api.fgaos.com.br';
  static const String signButtonLabel = 'ASSINAR E LIBERAR ACESSO';

  static const String clientPlaceholder =
      'o CONTRATANTE (CLIENTE) qualificado no momento do aceite eletrônico na plataforma';

  static const String contractorQualificationPlaceholder = '{{CONTRATADA_QUALIFICADA}}';

  static String get contractorQualification {
    final cnpjPart = companyCnpj.trim().isNotEmpty
        ? ', inscrita no CNPJ/MF sob nº $companyCnpj'
        : ', com dados cadastrais (CNPJ) disponíveis mediante solicitação a $supportEmail';
    return '$companyLegalName, sociedade empresária limitada, com sede em $companyAddress$cnpjPart, '
        'endereço eletrônico $supportEmail, site $companyWebsite, '
        'detentora da marca $companyTradeName e do ecossistema FGAOS, '
        'doravante denominada simplesmente "$companyTradeName"';
  }

  static String get canonicalBody {
    return '''
CONTRATO DE PRESTAÇÃO DE SERVIÇOS DE RASTREAMENTO E LICENCIAMENTO DE PLATAFORMA TECNOLÓGICA ($companyTradeName)

Pelo presente instrumento particular, $clientPlaceholder, e a CONTRATADA: $contractorQualificationPlaceholder; têm justo e acordado o presente contrato conforme as cláusulas e condições descritas a seguir:

CLÁUSULA PRIMEIRA – DO OBJETO
1.1. O presente Contrato tem por objeto a licença de uso temporária, não exclusiva e intransferível, da plataforma de software Sentinela GPS (nas versões aplicativo mobile e PWA/Web), bem como a prestação de serviços de rastreamento, monitoramento logístico e telemetria do(s) veículo(s) cadastrado(s) pelo CLIENTE, mediante o processamento e a exibição de informações enviadas pelo dispositivo rastreador (hardware) instalado no veículo, em tempo real ou com intervalos compatíveis com a conectividade do aparelho.
1.2. Integram o escopo contratual, quando disponíveis no plano contratado: histórico de rotas e paradas; alertas de velocidade; cercas virtuais (geofences) com notificações de entrada/saída; envio de comandos remotos via GPRS/internet e, quando aplicável, SMS; e demais funcionalidades exibidas na interface do aplicativo.

CLÁUSULA SEGUNDA – DAS CARACTERÍSTICAS TÉCNICAS E LIMITAÇÕES DO SISTEMA
2.1. O CLIENTE declara ter plena ciência de que o sistema de rastreamento do Sentinela GPS é composto por:
- Hardware (Rastreador): Dispositivo instalado no veículo (ex: modelo J16 ou compatível), responsável pela captação de coordenadas geográficas via satélite (GPS/GNSS);
- Transmissão: Chip de telemetria (SIM Card M2M/GPRS) que transmite os dados de localização por meio da rede celular das operadoras de telefonia móvel;
- Software (Plataforma): Servidor e banco de dados que processam as coordenadas e as disponibilizam no aplicativo do CLIENTE.

2.2. DAS ZONAS DE SOMBRA E FALHAS DE TRANSMISSÃO: O CLIENTE compreende e aceita que a transmissão de dados depende diretamente de redes de telecomunicações de terceiros. Portanto, a transmissão poderá apresentar indisponibilidade, atraso ou incorreção em decorrência de:
- Ausência de cobertura de rede celular na região onde o veículo se encontra ("zonas de sombra", garagens subterrâneas, túneis, áreas rurais ou encostas);
- Bloqueio ou interferência intencional do sinal por terceiros através de inibidores de frequência ("jammers");
- Instabilidade nas redes de dados GPRS das operadoras móveis ou falha temporária no satélite de posicionamento global (GPS).

2.3. MODO SLEEP (DESCANSO) DO VEÍCULO: Para preservação da bateria física do veículo, o rastreador configurado entra em modo sleep (repouso) após período de inatividade (ignição desligada). Neste período, as atualizações em tempo real são espaçadas ou pausadas até a nova detecção de ignição física ou movimentação física do veículo, conforme políticas do firmware e do sistema.

CLÁUSULA TERCEIRA – DA INSTALAÇÃO, HARDWARE E MANUTENÇÃO DO RASTREADOR
3.1. DA INSTALAÇÃO PELA CONTRATADA: A instalação física e elétrica do dispositivo rastreador no veículo do CLIENTE será realizada preferencialmente pela equipe técnica autorizada da CONTRATADA (FGA SOLUÇÕES TECNOLÓGICAS), em local, data e hora previamente agendados entre as Partes, salvo acordo expresso em contrário.
3.2. DA COMODATO DO EQUIPAMENTO: Salvo disposição diversa no plano ou nota fiscal de venda, o hardware rastreador permanece de propriedade da CONTRATADA, cedido em comodato ao CLIENTE enquanto vigente a assinatura. O CLIENTE responde por perda, furto, dano ou mau uso do equipamento.
3.3. DA GARANTIA E LIMITES TÉCNICOS: A CONTRATADA oferece garantia legal de 90 (noventa) dias sobre a instalação elétrica e física realizada por seus profissionais. A CONTRATADA fica integralmente isenta de qualquer responsabilidade civil por danos elétricos ou mecânicos resultantes de intervenções posteriores na fiação do veículo efetuadas por terceiros não autorizados, desgaste natural da bateria física do veículo ou sinistros externos que atinjam o hardware instalado.
3.4. DA OBRIGATORIEDADE DE TESTES: O CLIENTE obriga-se a realizar testes periódicos de funcionamento do sistema (a cada 30 dias), verificando se a localização posicional e o sinal de ignição estão sendo reportados corretamente na tela do aplicativo, acionando o suporte da CONTRATADA imediatamente caso note qualquer divergência ou ausência de sinal.

CLÁUSULA QUARTA – DO COMANDO DE BLOQUEIO DO MOTOR (CORTE DE COMBUSTÍVEL/IGNIÇÃO)
4.1. O aplicativo disponibiliza a ferramenta de "Bloqueio de Motor" (Corte de Combustível), permitindo o envio de comando para interrupção de corrente elétrica do veículo em caso de emergência ou roubo, via GPRS/internet e, quando disponível, SMS.
4.2. DA RESPONSABILIDADE EXCLUSIVA DO CLIENTE NO ACIONAMENTO: O acionamento deste comando é de decisão exclusiva, discricionária e sob inteira responsabilidade do CLIENTE. O CLIENTE declara expressamente ter conhecimento dos graves riscos de acidentes inerentes à parada repentina de motores térmicos ou elétricos.
4.3. REGRAS DE SEGURANÇA, TRAVA TÉCNICA E ISENÇÃO DE ACIDENTES:
- O comando de bloqueio deve ser utilizado preferencialmente com o veículo estacionado.
- A plataforma impede o envio remoto de bloqueio quando a última velocidade reportada for superior a 20 (vinte) km/h, medida de segurança que não substitui o dever de cautela do CLIENTE.
- O acionamento do bloqueio com o veículo em movimento (especialmente em rodovias, pontes, curvas ou trânsito de alta velocidade) pode causar a perda repentina do controle de direção, perda de assistência de frenagem (hidrovácuo) e travamento de sistemas auxiliares, gerando colisões e mortes.
- O Sentinela GPS não responderá, civil ou criminalmente, por acidentes, danos corporais, lesões físicas, mortes ou danos a terceiros decorrentes do uso inadequado do comando de bloqueio remoto.

CLÁUSULA QUINTA – DA NÃO-GARANTIA DE RECUPERAÇÃO E ISENÇÃO DE SEGURO
5.1. O SENTINELA GPS NÃO É SEGURADORA: O CLIENTE declara estar ciente de que o serviço contratado limita-se ao fornecimento da plataforma tecnológica para fins logísticos e de monitoramento posicional. O Sentinela GPS não garante, sob nenhuma hipótese, a recuperação de veículos furtados ou roubados, tampouco a inviolabilidade do veículo contra ações criminosas.
5.2. DA AUSÊNCIA DE DEVER DE INDENIZAR: O Sentinela GPS não substitui apólices de seguro de automóvel ou proteção de associações veiculares. Em caso de roubo, furto, apropriação indébita, incêndio, colisão ou qualquer sinistro envolvendo o veículo, o Sentinela GPS não pagará indenizações pelo valor do veículo, nem responderá por lucros cessantes, perdas financeiras ou danos morais causados ao CLIENTE ou a terceiros.

CLÁUSULA SEXTA – DA PRIVACIDADE, GEOLOCALIZAÇÃO E LGPD
6.1. O CLIENTE concede consentimento livre, expresso, informado e inequívoco para que o Sentinela GPS colete, armazene, processe e compartilhe seus dados de geolocalização física contínua, histórico de rotas, velocidade e status de ignição do veículo rastreado, em conformidade com a Lei Geral de Proteção de Dados (Lei nº 13.709/2018 - LGPD).
6.2. DA FINALIDADE: Os dados coletados serão tratados para a execução deste contrato, auditorias de sistema, aprimoramento de rotas, alertas contratados e segurança do próprio CLIENTE.
6.3. RETENÇÃO: Histórico de posições, rotas e eventos será mantido pelo prazo configurado no plano contratado ou, na ausência de configuração específica, por até 7 (sete) dias, podendo ser estendido conforme plano comercial. Registros de aceite contratual, faturamento e logs de segurança poderão ser mantidos por prazo superior, conforme obrigações legais.
6.4. DIREITOS DO TITULAR: O CLIENTE pode solicitar confirmação de tratamento, acesso, correção, portabilidade, anonimização, eliminação de dados desnecessários ou revogação de consentimento, quando aplicável, pelo e-mail $privacyEmail, observadas limitações legais e contratuais.
6.5. ENCARREGADO/DPO: O canal de privacidade e exercício de direitos LGPD é $privacyEmail.
6.6. COMPARTILHAMENTO COM AUTORIDADES: Em caso de ocorrência de sinistro (roubo/furto), o CLIENTE autoriza a disponibilização imediata do histórico e da localização em tempo real para as autoridades policiais ou judiciais competentes para fins de recuperação do veículo.
6.7. DA RESPONSABILIDADE DO CLIENTE PERANTE CONDUTORES TERCEIROS: O CLIENTE assume a obrigação de informar a qualquer terceiro (motorista profissional, empregado, cônjuge, parentes ou locatários) que conduzir o veículo que o mesmo está equipado com rastreador eletrônico em tempo real de localização e telemetria. O Sentinela GPS exime-se de qualquer responsabilidade por invasão de privacidade de condutores que não foram informados previamente pelo CLIENTE.

CLÁUSULA SÉTIMA – PREÇO, FATURAMENTO E SUSPENSÃO POR INADIMPLÊNCIA
7.1. Pela licença de uso da plataforma e serviços de rastreamento, o CLIENTE pagará a assinatura conforme plano contratado e prazos estabelecidos nas telas do aplicativo.
7.2. DO BLOQUEIO DE ACESSO POR INADIMPLÊNCIA: O atraso no pagamento das parcelas de assinatura mensal superior a 5 (cinco) dias corridos acarretará, independentemente de notificação judicial ou extrajudicial:
- A suspensão imediata do acesso do CLIENTE ao aplicativo de rastreamento e ao mapa de localização;
- A suspensão da transmissão de dados GPRS do dispositivo (desativação temporária do chip SIM Card de dados).
7.3. O restabelecimento do serviço dar-se-á em até 24 horas úteis após a compensação bancária do pagamento da pendência financeira.

CLÁUSULA OITAVA – VIGÊNCIA, RESCISÃO E DEVOLUÇÃO DO HARDWARE
8.1. O presente Contrato vige por prazo indeterminado, a contar da data de aceite eletrônico pelo CLIENTE.
8.2. Qualquer das partes poderá rescindir o presente contrato sem ônus a qualquer momento, mediante solicitação formal (por e-mail ou botão de cancelamento no app) com antecedência mínima de 30 (trinta) dias.
8.3. Em caso de rescisão ou cancelamento, o CLIENTE deverá permitir a retirada do rastreador ou devolver o equipamento em comodato, conforme orientação da CONTRATADA, no prazo de até 15 (quinze) dias úteis, salvo acordo diverso. Pendências financeiras, perda ou dano ao hardware serão apuradas conforme plano contratado.

CLÁUSULA NONA – FORÇA MAIOR E FALHAS DE TERCEIROS
9.1. Nenhuma das partes responderá por atrasos ou falhas decorrentes de caso fortuito ou força maior, incluindo, sem limitação: indisponibilidade de operadoras móveis, quedas de energia, ataques cibernéticos, falhas em datacenters, indisponibilidade de serviços de mapas ou plataformas integradas de terceiros, desde que comunicadas ou razoavelmente verificáveis.

CLÁUSULA DÉCIMA – DA VALIDADE DA ASSINATURA ELETRÔNICA
10.1. As partes reconhecem a plena validade jurídica do presente Contrato celebrado em formato digital, sendo o consentimento do CLIENTE formalizado mediante a marcação do checkbox eletrônico de aceite no aplicativo e o clique no botão "$signButtonLabel".
10.2. A assinatura digital eletrônica é realizada em estrita observância à Medida Provisória nº 2.200-2/2001 e ao Código Civil Brasileiro, servindo como comprovação de anuência e manifestação de vontade, sendo o registro do Aceite vinculado ao e-mail cadastrado, CPF/CNPJ informado, IP da transação, identificadores do dispositivo, versão do contrato e hash criptográfico do texto aceito.
10.3. Versão do contrato: $version. Última atualização: $lastUpdated.

CLÁUSULA DÉCIMA PRIMEIRA – ALTERAÇÕES CONTRATUAIS
11.1. A CONTRATADA poderá atualizar este contrato para refletir mudanças legais, operacionais ou novas funcionalidades. Alterações relevantes serão comunicadas por e-mail, aviso no aplicativo ou na tela de aceite, exigindo nova concordância quando necessário.

CLÁUSULA DÉCIMA SEGUNDA – LEI APLICÁVEL E FORO
12.1. Este contrato é regido pelas leis da República Federativa do Brasil.
12.2. Fica eleito o foro da comarca de Fortaleza/CE, com renúncia a qualquer outro, por mais privilegiado que seja, ressalvado o direito do consumidor pessoa física de demandar no foro de seu domicílio, quando aplicável o Código de Defesa do Consumidor.
Ao concordar eletronicamente e clicar no botão de assinatura, o CLIENTE declara ciência e concordância integral com todas as cláusulas do presente instrumento.
'''.trim();
  }

  static String buildContractText({String? clientQualification}) {
    final clientPart = clientQualification ?? clientPlaceholder;
    return canonicalBody
        .replaceAll(clientPlaceholder, clientPart)
        .replaceAll(contractorQualificationPlaceholder, contractorQualification);
  }

  /// Hash SHA-256 do texto canônico (sem personalização do cliente).
  /// Sincronizado com `servidor/src/sentinela_contract.js`.
  static const String canonicalTextHash =
      '7b858230e46928d0ffab30dc685d51c8ad242e513ece4bb61b8b9a1924f31d1a';
}
