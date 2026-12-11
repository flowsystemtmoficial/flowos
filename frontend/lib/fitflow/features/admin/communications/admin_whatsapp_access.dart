import 'package:flutter/material.dart';

class AdminWhatsappAccess extends StatelessWidget {
  const AdminWhatsappAccess({super.key});
  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white.withValues(alpha: .06),
    child: const Padding(
      padding: EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Acesso do administrador',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 8),
          Text(
            'O telefone cadastrado no perfil do administrador do CT tem acesso automático às consultas administrativas, sem código e sem prazo de expiração.',
          ),
          SizedBox(height: 12),
          Text(
            'Envie ADMIN pelo seu WhatsApp para consultar o resumo da inadimplência, alunos com mensalidades vencidas e maiores atrasos. Para consultar as opções públicas, envie MENU ALUNO.',
          ),
        ],
      ),
    ),
  );
}
