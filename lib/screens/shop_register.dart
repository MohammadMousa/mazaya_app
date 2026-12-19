import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../api.dart';
import '../labels.dart';
import '../ui.dart';

/// With a join token for a new number, without one for a signed-in user. Pops true when sent.
class ShopRegisterScreen extends StatefulWidget {
  const ShopRegisterScreen({super.key, this.joinToken});
  final String? joinToken;

  @override
  State<ShopRegisterScreen> createState() => _ShopRegisterScreenState();
}

class _ShopRegisterScreenState extends State<ShopRegisterScreen> {
  final _owner = TextEditingController(), _name = TextEditingController(), _license = TextEditingController();
  final _contact = TextEditingController(), _location = TextEditingController();
  final _branches = TextEditingController();
  int? _activity;
  List _tabs = const [];
  String? _logo, _logoName;

  @override
  void initState() {
    super.initState();
    Api.get('/api/categories')
        .then((all) {
          if (mounted) {
            setState(() => _tabs = (all as List).where((c) => c['parentId'] == null && c['startsOn'] == null).toList());
          }
        })
        .catchError((Object e) {
          if (mounted) showError(context, e);
        });
  }

  @override
  void dispose() {
    for (final c in [_owner, _name, _license, _contact, _location, _branches]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickLogo() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['png', 'jpg', 'jpeg'],
      withData: true,
    );
    final file = picked?.files.single;
    if (file?.bytes == null || !mounted) return;
    if (file!.bytes!.length > 500 * 1024) {
      await showError(context, ApiError(400, 'LOGO_TOO_LARGE', 'The logo must be under 500 KB'));
      return;
    }
    setState(() {
      _logo = base64Encode(file.bytes!);
      _logoName = file.name;
    });
  }

  Future<void> _submit() async {
    final shop = {
      'name': _name.text,
      'licenseNo': _license.text,
      'contactPhone': _contact.text,
      'activityId': _activity,
      'location': _location.text,
      'branches': [
        for (final line in _branches.text.split('\n'))
          if (line.trim().isNotEmpty) {'name': line.trim()},
      ],
      'logoBase64': _logo,
    };
    await (widget.joinToken == null
        ? Api.post('/api/merchant/register', shop)
        : Api.post('/api/auth/merchant-register', {'joinToken': widget.joinToken, 'ownerName': _owner.text, 'shop': shop}));
    if (mounted) {
      showDone(context, tr('وصل تسجيلك للإدارة', 'Sent to the admin'));
      Navigator.pop(context, true);
    }
  }

  Widget _field(TextEditingController c, String label, {TextInputType? type, int lines = 1}) => TextField(
    controller: c,
    keyboardType: type,
    maxLines: lines,
    decoration: InputDecoration(labelText: label),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('سجّل كتاجر', 'Register as a merchant'))),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        for (final w in [
          if (widget.joinToken != null) _field(_owner, tr('اسمك', 'Your name')),
          _field(_name, tr('اسم المحل', 'Shop name')),
          _field(_license, tr('رقم الرخصة التجارية', 'Trade licence number')),
          _field(_contact, tr('رقم التواصل', 'Contact number'), type: TextInputType.phone),
          DropdownButtonFormField<int>(
            initialValue: _activity,
            decoration: InputDecoration(labelText: tr('النشاط', 'Activity')),
            items: [for (final c in _tabs) DropdownMenuItem(value: c['id'] as int, child: Text(categoryName(c)))],
            onChanged: (v) => _activity = v,
          ),
          _field(_location, tr('الموقع', 'Location')),
          _field(_branches, tr('الفروع (سطر لكل فرع، اختياري)', 'Branches (one per line, optional)'), lines: 3),
          OutlinedButton.icon(
            onPressed: _pickLogo,
            icon: const Icon(Icons.image),
            label: Text(_logoName ?? tr('الشعار (اختياري)', 'Logo (optional)')),
          ),
          BusyButton(tr('إرسال التسجيل', 'Send'), _submit),
        ])
          Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: w),
      ],
    ),
  );
}
