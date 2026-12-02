import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const GlassMatchApp());

class PhoneModel {
  final String id;
  final String brand;
  final String model;
  const PhoneModel(this.id, this.brand, this.model);

  Map<String, dynamic> toJson() => {'id': id, 'brand': brand, 'model': model};
  factory PhoneModel.fromJson(Map<String, dynamic> j) =>
      PhoneModel(j['id'], j['brand'], j['model']);
  String get label => '$brand $model';
}

class FitRecord {
  final String sourceId;
  final String targetId;
  final String note;
  const FitRecord(this.sourceId, this.targetId, this.note);

  Map<String, dynamic> toJson() =>
      {'sourceId': sourceId, 'targetId': targetId, 'note': note};
  factory FitRecord.fromJson(Map<String, dynamic> j) =>
      FitRecord(j['sourceId'], j['targetId'], j['note'] ?? '');
}

class GlassMatchApp extends StatefulWidget {
  const GlassMatchApp({super.key});
  @override
  State<GlassMatchApp> createState() => _GlassMatchAppState();
}

class _GlassMatchAppState extends State<GlassMatchApp> {
  bool arabic = true;
  bool loading = true;
  List<PhoneModel> phones = [];
  List<FitRecord> fits = [];

  String tr(String ar, String fr) => arabic ? ar : fr;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final rawPhones = p.getString('phones');
    final rawFits = p.getString('fits');
    setState(() {
      phones = rawPhones == null
          ? [
              const PhoneModel('samsung_a15_4g', 'Samsung', 'Galaxy A15 4G'),
              const PhoneModel('oppo_a78_4g', 'OPPO', 'A78 4G'),
              const PhoneModel('redmi_a3', 'Xiaomi', 'Redmi A3'),
              const PhoneModel('iphone_13', 'Apple', 'iPhone 13'),
            ]
          : (jsonDecode(rawPhones) as List)
              .map((e) => PhoneModel.fromJson(e)).toList();
      fits = rawFits == null
          ? []
          : (jsonDecode(rawFits) as List)
              .map((e) => FitRecord.fromJson(e)).toList();
      loading = false;
    });
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('phones', jsonEncode(phones.map((e) => e.toJson()).toList()));
    await p.setString('fits', jsonEncode(fits.map((e) => e.toJson()).toList()));
  }

  Future<void> _addPhone() async {
    final brand = TextEditingController();
    final model = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr('إضافة هاتف', 'Ajouter un téléphone')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: brand, decoration: InputDecoration(labelText: tr('الشركة', 'Marque'))),
          TextField(controller: model, decoration: InputDecoration(labelText: tr('الموديل', 'Modèle'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('إلغاء', 'Annuler'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('حفظ', 'Enregistrer'))),
        ],
      ),
    );
    if (ok == true && brand.text.trim().isNotEmpty && model.text.trim().isNotEmpty) {
      final id = '${brand.text}_${model.text}'.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
      setState(() => phones.add(PhoneModel('${id}_${DateTime.now().millisecondsSinceEpoch}', brand.text.trim(), model.text.trim())));
      await _save();
    }
  }

  Future<void> _addFit(PhoneModel source) async {
    PhoneModel? target;
    final note = TextEditingController();
    final candidates = phones.where((p) => p.id != source.id).toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: Text(tr('تسجيل توافق الزجاج', 'Enregistrer une compatibilité')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(source.label, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          DropdownButtonFormField<PhoneModel>(
            isExpanded: true,
            decoration: InputDecoration(labelText: tr('الهاتف الآخر الذي يركب عليه', 'Autre téléphone compatible')),
            items: candidates.map((p) => DropdownMenuItem(value: p, child: Text(p.label))).toList(),
            onChanged: (v) => setDialog(() => target = v),
          ),
          TextField(controller: note, decoration: InputDecoration(labelText: tr('ملاحظة / دليل القياس', 'Note / preuve de mesure'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء', 'Annuler'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('حفظ', 'Enregistrer'))),
        ],
      )),
    );
    if (ok == true && target != null) {
      setState(() {
        fits.removeWhere((f) => (f.sourceId == source.id && f.targetId == target!.id) ||
            (f.sourceId == target!.id && f.targetId == source.id));
        fits.add(FitRecord(source.id, target!.id, note.text.trim()));
      });
      await _save();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'GlassMatch',
      theme: ThemeData(colorSchemeSeed: const Color(0xFF176B87), useMaterial3: true),
      home: Directionality(
        textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
        child: loading ? const Scaffold(body: Center(child: CircularProgressIndicator())) :
          HomePage(
            arabic: arabic,
            phones: phones,
            fits: fits,
            tr: tr,
            onLanguage: () => setState(() => arabic = !arabic),
            onAddPhone: _addPhone,
            onAddFit: _addFit,
          ),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  final bool arabic;
  final List<PhoneModel> phones;
  final List<FitRecord> fits;
  final String Function(String, String) tr;
  final VoidCallback onLanguage;
  final VoidCallback onAddPhone;
  final Future<void> Function(PhoneModel) onAddFit;
  const HomePage({super.key, required this.arabic, required this.phones,
    required this.fits, required this.tr, required this.onLanguage,
    required this.onAddPhone, required this.onAddFit});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final search = TextEditingController();
  PhoneModel? selected;

  @override
  Widget build(BuildContext context) {
    final q = search.text.toLowerCase().trim();
    final results = widget.phones.where((p) => p.label.toLowerCase().contains(q)).toList();
    final matches = selected == null ? <PhoneModel>[] : widget.fits
      .where((f) => f.sourceId == selected!.id || f.targetId == selected!.id)
      .map((f) => widget.phones.where((p) => p.id == (f.sourceId == selected!.id ? f.targetId : f.sourceId)))
      .where((x) => x.isNotEmpty).map((x) => x.first).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('GlassMatch', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [TextButton(onPressed: widget.onLanguage,
          child: Text(widget.arabic ? 'FR' : 'عربي'))],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: widget.onAddPhone,
        icon: const Icon(Icons.add),
        label: Text(widget.tr('إضافة هاتف', 'Ajouter')),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Text(widget.tr('اعثر على الزجاج المتوافق', 'Trouvez le verre compatible'),
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(widget.tr('ابحث عن موديل الهاتف ثم راجع التوافقات المسجلة والمتحقق منها.',
              'Recherchez un modèle puis consultez les compatibilités enregistrées et vérifiées.')),
            const SizedBox(height: 16),
            TextField(controller: search, onChanged: (_) => setState(() => selected = null),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: widget.tr('مثال: Galaxy A15 4G', 'Ex. : Galaxy A15 4G'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              )),
            const SizedBox(height: 10),
            ...results.map((p) => Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.phone_android)),
                title: Text(p.label),
                subtitle: Text(widget.tr('اضغط لعرض التوافق', 'Touchez pour voir les compatibilités')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => setState(() => selected = p),
              ),
            )),
            if (selected != null) ...[
              const Divider(height: 28),
              Text(selected!.label, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              if (matches.isEmpty)
                Card(child: Padding(padding: const EdgeInsets.all(16), child: Text(
                  widget.tr('لا توجد توافقات مؤكدة مسجلة بعد. لا تفترض أن زجاج هاتف آخر مناسب.',
                    'Aucune compatibilité confirmée pour le moment. Ne supposez pas qu’un verre d’un autre modèle convient.'))))
              else ...matches.map((p) => Card(child: ListTile(
                leading: const Icon(Icons.verified_outlined, color: Colors.green),
                title: Text(p.label),
                subtitle: Text(widget.tr('توافق مسجل يدوياً — تحقق من سجل القياس',
                  'Compatibilité saisie manuellement — vérifier la preuve de mesure')),
              ))),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => widget.onAddFit(selected!),
                icon: const Icon(Icons.add_link),
                label: Text(widget.tr('إضافة هاتف متوافق', 'Ajouter un téléphone compatible')),
              ),
            ],
            const SizedBox(height: 24),
            Text(widget.tr('تنبيه: قاعدة البيانات الأولية لا تحتوي على توافقات مؤكدة.',
              'Note : la base initiale ne contient aucune compatibilité confirmée.'),
              style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
      ),
    );
  }
}
