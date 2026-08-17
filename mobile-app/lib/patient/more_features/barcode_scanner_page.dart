import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/utils/swipeable_page_route.dart';
import 'food_log_page.dart';
import 'manual_food_entry_page.dart';

class BarcodeScannerPage extends StatefulWidget {
  final int? patientId;

  const BarcodeScannerPage({super.key, this.patientId});

  @override
  State<BarcodeScannerPage> createState() => _BarcodeScannerPageState();
}

class _BarcodeScannerPageState extends State<BarcodeScannerPage> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
  );
  bool _isProcessing = false;
  bool _hasScanned = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleBarcode(BarcodeCapture capture) async {
    if (_isProcessing || _hasScanned) return;

    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final barcode = barcodes.first;
    if (barcode.rawValue == null) return;

    setState(() {
      _isProcessing = true;
      _hasScanned = true;
    });

    // Stop camera to save resources
    await _controller.stop();

    try {
      // Fetch food from backend (checks DB first, then OpenFoodFacts)
      final food = await ApiService.getFoodByBarcode(barcode.rawValue!);

      if (!mounted) return;

      if (food != null) {
        // Food found - check if it's from database (saved previously) or OpenFoodFacts
        final source = food['source'] ?? 'unknown';
        if (source == 'database' || source == 'manual') {
          // Show brief message that saved data is being loaded
          if (mounted) {
            CustomDialogs.showInfoSnackBar(
              context,
              'Found saved food information!',
            );
          }
        }
        
        // Navigate to FoodLogPage
        Navigator.of(context).pushReplacement(
          SwipeablePageRoute.create(
            builder: (_) => FoodLogPage(
              food: food,
              patientId: widget.patientId,
            ),
          ),
        );
      } else {
        // Food not found - show options
        _showFoodNotFoundDialog(barcode.rawValue!);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _hasScanned = false;
      });
      CustomDialogs.showErrorSnackBar(
        context,
        'Failed to lookup food: ${e.toString()}',
      );
      // Restart camera
      await _controller.start();
    }
  }

  void _showFoodNotFoundDialog(String barcode) {
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Product Not Found'),
        content: Text(
          'The barcode "$barcode" was not found in our database or OpenFoodFacts.\n\nWould you like to add it manually?',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pop(); // Close scanner
            },
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pushReplacement(
                SwipeablePageRoute.create(
                  builder: (_) => ManualFoodEntryPage(
                    barcode: barcode,
                    patientId: widget.patientId,
                  ),
                ),
              );
            },
            child: const Text('Add Manually'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        title: const Text(
          'Scan Barcode',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.white,
            letterSpacing: -0.4,
          ),
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          // Camera view
          MobileScanner(
            controller: _controller,
            onDetect: _handleBarcode,
          ),
          // Overlay with scanning guide
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.7),
                  Colors.transparent,
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.7),
                ],
                stops: const [0.0, 0.2, 0.8, 1.0],
              ),
            ),
            child: Column(
              children: [
                const Spacer(),
                // Scanning frame
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 40),
                  height: 200,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: CupertinoColors.activeBlue,
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                    child: _isProcessing
                        ? const CupertinoActivityIndicator(
                            color: Colors.white,
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                CupertinoIcons.barcode_viewfinder,
                                color: CupertinoColors.activeBlue,
                                size: 48,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Position barcode within frame',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 24),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 40),
                  child: Text(
                    'Make sure the barcode is clearly visible and well-lit',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const Spacer(),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
