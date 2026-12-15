import 'dart:io';

import 'package:flutter/services.dart'
    show
        Clipboard,
        ClipboardData,
        MethodChannel,
        MissingPluginException,
        PlatformException;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flowphone/premium_service.dart';

const _screenshotChannel = MethodChannel('com.flowphone.flowphone/auto_reply');

class ScreenshotReplyPage extends StatefulWidget {
  const ScreenshotReplyPage({super.key});

  @override
  State<ScreenshotReplyPage> createState() => _ScreenshotReplyPageState();
}

class _ScreenshotReplyPageState extends State<ScreenshotReplyPage> {
  final _picker = ImagePicker();
  final _contextController = TextEditingController();
  final _replyController = TextEditingController();
  XFile? _image;
  String _tone = 'Naturel';
  static const _tones = [
    'Naturel',
    'Professionnel',
    'Drôle',
    'Chaleureux',
    'Refus poli',
    'Rizz (style TikTok)',
    'Drague extra',
  ];
  bool _loading = false;

  @override
  void dispose() {
    _contextController.dispose();
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _pickScreenshot() async {
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 65,
      );
      if (image == null || !mounted) return;
      setState(() {
        _image = image;
        _replyController.clear();
      });
    } on PlatformException catch (error) {
      _showMessage('Impossible d’ouvrir les images : ${error.message}');
    }
  }

  Future<void> _suggestReply() async {
    final image = _image;
    if (image == null || _loading) return;
    if (!PremiumService.instance.canUseFeature(Feature.screenshotReply)) {
      _showMessage(
        'La réponse par capture d\'écran est une fonctionnalité Premium. '
        'Passez Premium pour l’activer.',
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final suggestion = await _screenshotChannel.invokeMethod<String>(
        'suggestReplyFromScreenshot',
        {
          'imagePath': image.path,
          'context': 'Ton souhaité : $_tone. ${_contextController.text.trim()}',
        },
      );
      if (!mounted) return;
      final reply = suggestion?.trim() ?? '';
      if (reply.isEmpty) {
        _showMessage('Le fournisseur IA n’a renvoyé aucune suggestion.');
      } else {
        setState(() => _replyController.text = reply);
      }
    } on PlatformException catch (error) {
      _showMessage(error.message ?? 'La génération de la réponse a échoué.');
    } on MissingPluginException {
      _showMessage('La suggestion par capture est disponible sur Android.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _copyReply() async {
    final reply = _replyController.text.trim();
    if (reply.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: reply));
    if (mounted) _showMessage('Réponse copiée.');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
    children: [
      const Text(
        'RÉPONSE PAR CAPTURE',
        style: TextStyle(
          color: Color(0xFF6658F5),
          fontSize: 11,
          letterSpacing: 1.1,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 5),
      const Text(
        'Une réponse adaptée, à relire avant envoi.',
        style: TextStyle(
          color: Color(0xFF20203A),
          fontSize: 22,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 16),
      Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _loading ? null : _pickScreenshot,
          child: Container(
            constraints: const BoxConstraints(minHeight: 190),
            alignment: Alignment.center,
            child: _image == null
                ? const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.add_photo_alternate_outlined,
                        size: 46,
                        color: Color(0xFF6658F5),
                      ),
                      SizedBox(height: 10),
                      Text('Choisir une capture d’écran'),
                      SizedBox(height: 4),
                      Text(
                        'PNG ou JPEG · traitée uniquement pour la suggestion',
                        style: TextStyle(
                          color: Color(0xFF85859A),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  )
                : Image.file(
                    File(_image!.path),
                    fit: BoxFit.contain,
                    height: 320,
                    errorBuilder: (context, error, stackTrace) => const Text(
                      'Aperçu indisponible. Vous pouvez quand même générer la réponse.',
                    ),
                  ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: _loading ? null : _pickScreenshot,
        icon: const Icon(Icons.photo_library_outlined),
        label: Text(_image == null ? 'Choisir une image' : 'Changer l’image'),
      ),
      const SizedBox(height: 14),
      Wrap(
        spacing: 8,
        children: [
          for (final tone in _tones)
            ChoiceChip(
              label: Text(tone),
              selected: _tone == tone,
              onSelected: _loading
                  ? null
                  : (_) => setState(() => _tone = tone),
            ),
        ],
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _contextController,
        maxLines: 3,
        decoration: const InputDecoration(
          labelText: 'Contexte supplémentaire (facultatif)',
          hintText: 'Ex. Je veux répondre avec tact et proposer un autre jour.',
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 8),
      const Text(
        'La capture est envoyée au fournisseur IA configuré pour créer une suggestion. Elle n’est pas enregistrée dans Supabase et rien n’est envoyé automatiquement.',
        style: TextStyle(color: Color(0xFF85859A), fontSize: 11, height: 1.4),
      ),
      const SizedBox(height: 14),
      FilledButton.icon(
        onPressed: _image == null || _loading ? null : _suggestReply,
        icon: _loading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.auto_awesome),
        label: Text(_loading ? 'Analyse en cours…' : 'Proposer une réponse'),
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          backgroundColor: const Color(0xFF6658F5),
        ),
      ),
      if (_replyController.text.isNotEmpty) ...[
        const SizedBox(height: 20),
        const Text(
          'Votre suggestion',
          style: TextStyle(
            color: Color(0xFF20203A),
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _replyController,
          minLines: 3,
          maxLines: 8,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: 'Modifiez la réponse avant de la copier.',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _copyReply,
          icon: const Icon(Icons.copy),
          label: const Text('Copier la réponse'),
        ),
      ],
    ],
  );
}
