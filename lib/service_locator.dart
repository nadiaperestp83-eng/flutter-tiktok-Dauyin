import 'package:tiktok_flutter/screens/feed_viewmodel.dart';
import 'package:get_it/get_it.dart';

final locator = GetIt.instance;

void setup() {
  // Lazy: só constrói o FeedViewModel (que já dispara a busca do feed) na
  // primeira vez que alguém pedir ele de verdade — ou seja, quando o
  // FeedScreen abre, depois do login. Com registerSingleton (eager) ele
  // era criado na largada do app, antes até do login, e se aquela única
  // tentativa de buscar o feed falhasse (rede ainda instável no boot), a
  // tela ficava presa em branco pro resto da sessão.
  locator.registerLazySingleton<FeedViewModel>(() => FeedViewModel());
}
