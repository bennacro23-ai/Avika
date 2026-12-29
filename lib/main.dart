import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const especes = ['Poulets', 'Dindons'];
const depenses = ['Alimentation', 'Vaccins', 'Autres dépenses'];

void main() => runApp(const Avika());

class Avika extends StatelessWidget {
  const Avika({super.key});
  ThemeData theme(Brightness b) => ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2E7D32), brightness: b));
  @override
  Widget build(BuildContext context) => MaterialApp(
      title: 'AVIKA',
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      home: const Accueil());
}

class Accueil extends StatefulWidget {
  const Accueil({super.key});
  @override
  State<Accueil> createState() => _AccueilState();
}

class _AccueilState extends State<Accueil> {
  List<Map<String, dynamic>> mouvements = [], argent = [];
  int page = 0;
  int annee = DateTime.now().year.clamp(2026, 2046).toInt();
  bool pret = false;

  @override
  void initState() {
    super.initState();
    charger();
  }

  Future<void> charger() async {
    final p = await SharedPreferences.getInstance();
    List<Map<String, dynamic>> lire(String k) =>
        (jsonDecode(p.getString(k) ?? '[]') as List).cast<Map<String, dynamic>>();
    setState(() {
      mouvements = lire('mouvements');
      argent = lire('argent');
      pret = true;
    });
  }

  Future<void> sauver() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('mouvements', jsonEncode(mouvements));
    await p.setString('argent', jsonEncode(argent));
  }

  int stock(int b, String e) => mouvements
      .where((m) => m['b'] == b && m['e'] == e)
      .fold(0, (s, m) => s + (m['q'] as int));

  String date(String iso) {
    final d = DateTime.parse(iso);
    return '${d.day}/${d.month}/${d.year}';
  }

  void message(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<String?> saisir(String titre, String aide) {
    var texte = '';
    return showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text(titre),
              content: TextField(
                  autofocus: true,
                  keyboardType: TextInputType.text,
                  decoration: InputDecoration(hintText: aide),
                  onChanged: (v) => texte = v),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annuler')),
                FilledButton(onPressed: () => Navigator.pop(c, texte), child: const Text('Valider')),
              ],
            ));
  }

  Future<void> bouger(int b, String e) async {
    final t = await saisir('Bâtiment $b : $e', 'Ex. +90 ou -76');
    if (t == null) return;
    final q = int.tryParse(t.replaceAll(' ', ''));
    if (q == null || q == 0) return message('Nombre invalide');
    if (stock(b, e) + q < 0) return message('Le stock ne peut pas être négatif');
    setState(() => mouvements
        .add({'b': b, 'e': e, 'q': q, 'd': DateTime.now().toIso8601String()}));
    await sauver();
  }

  Future<void> ajouter(String type) async {
    final t = await saisir(type, 'Montant en FCFA');
    if (t == null) return;
    final m = int.tryParse(t.replaceAll(' ', ''));
    if (m == null || m <= 0) return message('Montant invalide');
    setState(() => argent
        .add({'t': type, 'm': m, 'd': DateTime.now().toIso8601String()}));
    await sauver();
  }

  List<Widget> batiments() => [
        for (var b = 1; b <= 3; b++)
          Card(
              child: Column(children: [
            ListTile(title: Text('Bâtiment $b', style: const TextStyle(fontWeight: FontWeight.bold))),
            for (final e in especes)
              ListTile(
                  title: Text(e),
                  subtitle: const Text('Toucher pour ajouter ou retirer'),
                  trailing: Text('${stock(b, e)}', style: const TextStyle(fontSize: 22)),
                  onTap: () => bouger(b, e)),
          ])),
        const ListTile(title: Text('Historique')),
        for (final m in mouvements.reversed)
          ListTile(
              dense: true,
              title: Text('Bâtiment ${m['b']} · ${m['e']}'),
              subtitle: Text(date(m['d'])),
              trailing: Text('${m['q'] > 0 ? '+' : ''}${m['q']}')),
      ];

  List<Widget> finances(List<String> types) => [
        for (final t in types)
          Padding(
              padding: const EdgeInsets.all(4),
              child: FilledButton.icon(
                  onPressed: () => ajouter(t), icon: const Icon(Icons.add), label: Text(t))),
        for (final a in argent.reversed.where((a) => types.contains(a['t'])))
          ListTile(
              title: Text(a['t']),
              subtitle: Text(date(a['d'])),
              trailing: Text('${a['m']} FCFA')),
      ];

  List<Widget> bilan() => [
        DropdownButton<int>(
            value: annee,
            items: [for (var a = 2026; a <= 2046; a++) DropdownMenuItem(value: a, child: Text('$a'))],
            onChanged: (v) => setState(() => annee = v!)),
        for (var t = 1; t <= 4; t++) trimestre(t),
      ];

  Widget trimestre(int t) {
    var recettes = 0, sorties = 0;
    for (final a in argent) {
      final d = DateTime.parse(a['d']);
      if (d.year != annee || (d.month - 1) ~/ 3 + 1 != t) continue;
      if (a['t'] == 'Vente') {
        recettes += a['m'] as int;
      } else {
        sorties += a['m'] as int;
      }
    }
    return Card(
        child: ListTile(
            title: Text('Trimestre $t : ${recettes - sorties} FCFA'),
            subtitle: Text('Recettes $recettes · Dépenses $sorties')));
  }

  @override
  Widget build(BuildContext context) {
    const titres = ['Bâtiments', 'Ventes', 'Dépenses', 'Bilan'];
    const icones = [Icons.home_work, Icons.sell, Icons.shopping_cart, Icons.bar_chart];
    return Scaffold(
      appBar: AppBar(title: Text('AVIKA · ${titres[page]}')),
      body: !pret
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: switch (page) {
                0 => batiments(),
                1 => finances(['Vente']),
                2 => finances(depenses),
                _ => bilan(),
              }),
      bottomNavigationBar: NavigationBar(
          selectedIndex: page,
          onDestinationSelected: (i) => setState(() => page = i),
          destinations: [
            for (var i = 0; i < 4; i++)
              NavigationDestination(icon: Icon(icones[i]), label: titres[i])
          ]),
    );
  }
}
