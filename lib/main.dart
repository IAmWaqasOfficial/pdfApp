import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: PdfAnnotatorApp(),
  ));
}

class PdfAnnotatorApp extends StatefulWidget {
  const PdfAnnotatorApp({super.key});
  @override
  State<PdfAnnotatorApp> createState() => _PdfAnnotatorAppState();
}

class _PdfAnnotatorAppState extends State<PdfAnnotatorApp> {
  PdfDocument? _document;
  Uint8List? _pdfBytes;
  String? _fileName;
  final PdfViewerController _viewerController = PdfViewerController();
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    _requestStoragePermissions();
  }

  Future<void> _requestStoragePermissions() async {
    if (Platform.isAndroid) {
      if (await Permission.manageExternalStorage.isGranted) return;

      var status = await Permission.manageExternalStorage.request();
      if (!status.isGranted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Storage permission denied')),
        );
      }
    }
  }

  Future<void> _pickPDF() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (result != null && result.files.single.path != null) {
      final path = result.files.single.path!;
      final bytes = await File(path).readAsBytes();

      setState(() {
        _document = PdfDocument(inputBytes: bytes);
        _pdfBytes = bytes;
        _fileName = path.split('/').last;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Loaded: $_fileName')),
      );
    }
  }

  Future<void> _addTextAtTap(Offset tapPosition, Size viewerSize) async {
    if (_document == null) return;

    final String? text = await _getTextFromUser();
    if (text == null || text.trim().isEmpty) return;

    final int pageIndex = _currentPage - 1;
    final PdfPage page = _document!.pages[pageIndex];

    final double pageWidth = page.size.width;
    final double pageHeight = page.size.height;

    final double scaleX = pageWidth / viewerSize.width;
    final double scaleY = pageHeight / viewerSize.height;

    final double pdfX = tapPosition.dx * scaleX;
    final double pdfY = pageHeight - (tapPosition.dy * scaleY);

    final PdfFont font = PdfStandardFont(PdfFontFamily.helvetica, 22);
    page.graphics.drawString(
      text,
      font,
      brush: PdfBrushes.red,
      bounds: Rect.fromLTWH(pdfX, pdfY, 300, 30),
    );

    final List<int> updatedBytes = await _document!.save();

    _document!.dispose();

    setState(() {
      _pdfBytes = Uint8List.fromList(updatedBytes);
      _document = PdfDocument(inputBytes: _pdfBytes);
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Text added')),
    );
  }

  Future<void> _savePDF() async {
    if (_pdfBytes == null) return;

    try {
      final downloadsDir = Directory('/storage/emulated/0/Download');
      if (!await downloadsDir.exists()) {
        await downloadsDir.create(recursive: true);
      }

      final file = File('${downloadsDir.path}/annotated_output.pdf');
      await file.writeAsBytes(_pdfBytes!, flush: true);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved to: ${file.path}')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save PDF: $e')),
      );
    }
  }

  Future<String?> _getTextFromUser() async {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Enter Text'),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.red, fontSize: 22),
          decoration: const InputDecoration(hintText: 'Enter your text'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PDF'),
        actions: [
          IconButton(icon: const Icon(Icons.folder_open), onPressed: _pickPDF),
          IconButton(icon: const Icon(Icons.save), onPressed: _savePDF),
        ],
      ),
      body: _pdfBytes == null
          ? const Center(child: Text('Pick a PDF to start.'))
          : LayoutBuilder(
        builder: (context, constraints) {
          return GestureDetector(
            onTapUp: (details) {
              final tapPosition = details.localPosition;
              _addTextAtTap(tapPosition, constraints.biggest);
            },
            child: Stack(
              children: [
                SfPdfViewer.memory(
                  _pdfBytes!,
                  controller: _viewerController,
                  onPageChanged: (details) {
                    _currentPage = details.newPageNumber;
                  },
                ),
                Positioned.fill(
                  child: Container(color: Colors.transparent),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
