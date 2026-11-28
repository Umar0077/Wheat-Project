import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/auth_service.dart';
import '../services/classifier_service.dart';
import '../theme.dart';
import 'login_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _picker = ImagePicker();
  File? _file;
  ScanResult? _result;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _recoverImage();
  }

  Future<void> _recoverImage() async {
    try {
      final lost = await _picker.retrieveLostData();
      if (!mounted) return;
      if (lost.files?.isNotEmpty ?? false) {
        setState(() => _file = File(lost.files!.first.path));
      }
      if (lost.exception != null) {
        setState(
          () => _error = 'Image selection was interrupted. Please try again.',
        );
      }
    } catch (_) {
      /* A fresh selection remains available. */
    }
  }

  Future<void> _pick(ImageSource source) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final x = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 95,
      );
      if (x == null || !mounted) return;
      setState(() {
        _file = File(x.path);
        _result = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not access the camera or gallery. Allow access in Android Settings, or choose another image.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _analyze() async {
    if (_file == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await ClassifierService.instance.analyze(_file!);
      if (mounted) setState(() => _result = result);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logout() async {
    await AuthService.instance.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'WheatGuard',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        backgroundColor: kGreen,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(Icons.logout),
            onPressed: _busy ? null : _logout,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Hello, ${user?.name.split(' ').first ?? 'farmer'} 👋',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Check your wheat, right where you grow it. Classification and leaf severity work offline.',
            style: TextStyle(color: Colors.grey.shade700),
          ),
          const SizedBox(height: 18),
          _ImagePreview(file: _file, busy: _busy),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy ? null : () => _pick(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera),
                  label: const Text('Camera'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Gallery'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (_file == null)
            const _InfoCard(
              color: Colors.green,
              icon: Icons.eco_outlined,
              title: 'A clear photo makes a difference',
              body:
                  'Use one leaf on a plain neutral background. Keep the whole leaf visible, focus carefully and use even daylight. Spike photos support classification only.',
            ),
          if (_file != null) ...[
            FilledButton.icon(
              onPressed: _busy ? null : _analyze,
              icon: const Icon(Icons.auto_awesome),
              label: Text(_busy ? 'Analyzing...' : 'Analyze wheat'),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _file = null;
                      _result = null;
                      _error = null;
                    }),
              child: const Text('Clear image'),
            ),
          ],
          if (_error != null)
            _InfoCard(
              color: Colors.red,
              icon: Icons.error_outline,
              title: 'Could not analyze image',
              body: _error!,
            ),
          if (_result != null) ScanResultView(result: _result!),
        ],
      ),
    );
  }
}

class _ImagePreview extends StatelessWidget {
  final File? file;
  final bool busy;
  const _ImagePreview({required this.file, required this.busy});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 260,
        color: Colors.white,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (file == null)
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.image_search,
                    size: 56,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'No image selected',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ],
              )
            else
              Image.file(
                file!,
                fit: BoxFit.contain,
                errorBuilder: (_, error, stack) => const Center(
                  child: Text('Cannot preview this image. Choose another.'),
                ),
              ),
            if (busy)
              Container(
                color: Colors.black54,
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: Colors.white),
                    SizedBox(height: 12),
                    Text(
                      'Analyzing…',
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ScanResultView extends StatelessWidget {
  final ScanResult result;
  const ScanResultView({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    // Module 1 rejected the image.
    if (!result.isWheat) {
      return _InfoCard(
        color: Colors.orange,
        icon: Icons.block,
        title: 'Not a wheat image',
        body:
            'This photo does not look like a wheat leaf '
            '(wheat match: ${(result.wheatProbability * 100).toStringAsFixed(1)}%). '
            'Please capture a clear, close-up photo of a wheat leaf.',
      );
    }

    // Module 2: disease detected (or healthy).
    final name = ClassifierService.prettyName(result.disease!);
    final healthy = result.disease == 'Healthy';
    final conf = result.confidence!;
    final color = healthy ? kGreen : Colors.deepOrange;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    healthy ? Icons.check_circle : Icons.coronavirus_outlined,
                    color: color,
                    size: 30,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      conf < ClassifierService.lowConfidence
                          ? 'Uncertain prediction: $name'
                          : healthy
                          ? 'Likely healthy leaf'
                          : 'Likely: $name',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Confidence: ${(conf * 100).toStringAsFixed(1)}%',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (conf < ClassifierService.lowConfidence) ...[
                const SizedBox(height: 8),
                Text(
                  'Low confidence. Retake the photo in good light for a clearer result.',
                  style: TextStyle(color: Colors.grey.shade800),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (result.severity != null) ...[
          const Text(
            'Leaf severity estimate',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          if (result.severity!.warning != null)
            _InfoCard(
              color: Colors.orange,
              icon: Icons.info_outline,
              title: 'Severity unavailable',
              body: result.severity!.warning!,
            ),
          if (result.severity!.percentage != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.memory(
                result.severity!.overlay!,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${result.severity!.percentage!.toStringAsFixed(1)}% estimated affected area',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            Text('${result.severity!.stage} stage'),
            if (result.severity!.coverageNote != null)
              Text(
                result.severity!.coverageNote!,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: result.severity!.percentage! / 100,
              minHeight: 12,
              color: color,
            ),
            const SizedBox(height: 8),
            Text(
              '${result.severity!.infectedPixels} suspected lesion pixels / ${result.severity!.leafPixels} leaf pixels. Pink highlights suspected lesions; background is dimmed.',
            ),
          ],
          const SizedBox(height: 12),
          const Text(
            'Color-based estimate, not a confirmed agricultural diagnosis. Stage thresholds (25% and 50%) are provisional. Shadows, leaf aging and similar-colored backgrounds can affect the estimate.',
          ),
          const SizedBox(height: 24),
        ],
        const Text(
          'All class scores',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        for (final e in result.ranking)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 96,
                  child: Text(ClassifierService.prettyName(e.key)),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: e.value,
                      minHeight: 10,
                      backgroundColor: Colors.grey.shade300,
                      color: e.key == result.disease
                          ? color
                          : Colors.grey.shade500,
                    ),
                  ),
                ),
                SizedBox(
                  width: 56,
                  child: Text(
                    '${(e.value * 100).toStringAsFixed(1)}%',
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  final MaterialColor color;
  final IconData icon;
  final String title;
  final String body;
  const _InfoCard({
    required this.color,
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.shade50,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color.shade700, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: color.shade800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(body, style: TextStyle(color: color.shade900)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
