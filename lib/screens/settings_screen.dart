import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Material;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tiktok_flutter/services/auth_service.dart';

/// "Configurações e privacidade", no estilo iOS (CupertinoPageScaffold +
/// lista agrupada) — de propósito sem nada do visual "Material You" do
/// Android. Os itens aqui ainda não têm uma tela de verdade por trás (o
/// app não tem sistema de notificações, anúncios, etc.), então por ora só
/// mostram "Em breve" ao tocar; "Sair da conta" é o único que funciona de
/// fato.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Sair da conta'),
        content: const Text('Tem certeza que deseja sair?'),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sair'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await AuthService().signOut();
      // O StreamBuilder no main.dart detecta o logout e volta pro
      // AuthScreen sozinho, não precisa navegar manualmente daqui.
    }
  }

  void _comingSoon(BuildContext context, String title) {
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text(title),
        content: const Text('Essa opção ainda não está disponível.'),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // CupertinoListTile exige um Material ancestral pra alguns efeitos
    // internos (ink/splash não existem no Cupertino, mas o widget ainda
    // assume o contexto); um Material transparente resolve sem puxar nada
    // do tema Material da tela.
    return Material(
      color: CupertinoColors.systemBackground,
      child: CupertinoPageScaffold(
        navigationBar: const CupertinoNavigationBar(
          middle: Text('Configurações e privacidade'),
        ),
        child: SafeArea(
          child: ListView(
            children: [
              CupertinoListSection.insetGrouped(
                header: const Text('CONTA'),
                children: [
                  CupertinoListTile(
                    leading: const Icon(CupertinoIcons.person),
                    title: const Text('Gerenciar conta'),
                    trailing: const CupertinoListTileChevron(),
                    onTap: () => _comingSoon(context, 'Gerenciar conta'),
                  ),
                  CupertinoListTile(
                    leading: const Icon(CupertinoIcons.lock),
                    title: const Text('Privacidade'),
                    trailing: const CupertinoListTileChevron(),
                    onTap: () => _comingSoon(context, 'Privacidade'),
                  ),
                ],
              ),
              CupertinoListSection.insetGrouped(
                header: const Text('CONTEÚDO E ATIVIDADE'),
                children: [
                  CupertinoListTile(
                    leading: const Icon(CupertinoIcons.film),
                    title: const Text('Preferências de conteúdo'),
                    trailing: const CupertinoListTileChevron(),
                    onTap: () =>
                        _comingSoon(context, 'Preferências de conteúdo'),
                  ),
                  CupertinoListTile(
                    leading: const Icon(CupertinoIcons.bell),
                    title: const Text('Notificações'),
                    trailing: const CupertinoListTileChevron(),
                    onTap: () => _comingSoon(context, 'Notificações'),
                  ),
                  CupertinoListTile(
                    leading: const Icon(CupertinoIcons.cloud_download),
                    title: const Text('Publicar e baixar'),
                    trailing: const CupertinoListTileChevron(),
                    onTap: () => _comingSoon(context, 'Publicar e baixar'),
                  ),
                  CupertinoListTile(
                    leading: const Icon(CupertinoIcons.textformat),
                    title: const Text('Idioma do app'),
                    trailing: const Text(
                      'Português',
                      style: TextStyle(color: CupertinoColors.systemGrey),
                    ),
                    onTap: () => _comingSoon(context, 'Idioma do app'),
                  ),
                  CupertinoListTile(
                    leading: const Icon(CupertinoIcons.house),
                    title: const Text('Sincronização Familiar'),
                    trailing: const CupertinoListTileChevron(),
                    onTap: () =>
                        _comingSoon(context, 'Sincronização Familiar'),
                  ),
                  CupertinoListTile(
                    leading: const Icon(CupertinoIcons.group),
                    title: const Text('Controle de público'),
                    trailing: const CupertinoListTileChevron(),
                    onTap: () => _comingSoon(context, 'Controle de público'),
                  ),
                ],
              ),
              CupertinoListSection.insetGrouped(
                children: [
                  CupertinoListTile(
                    title: const Text(
                      'Sair da conta',
                      style: TextStyle(color: CupertinoColors.systemRed),
                    ),
                    onTap: () => _confirmSignOut(context),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
