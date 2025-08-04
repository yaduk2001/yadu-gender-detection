import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_ml_kit/google_ml_kit.dart';
import 'dart:io';

class DetectionPage extends StatefulWidget {
  const DetectionPage({super.key});

  @override
  State<DetectionPage> createState() => _DetectionPageState();
}

class _DetectionPageState extends State<DetectionPage> {
  XFile? _image;
  final ImagePicker _picker = ImagePicker();
  String _resultText = '';
  bool _isProcessing = false;

  Future<void> _getImage(ImageSource source) async {
    setState(() {
      _isProcessing = true;
      _resultText = '';
    });

    final XFile? selectedImage = await _picker.pickImage(source: source);
    if (selectedImage != null) {
      setState(() {
        _image = selectedImage;
      });
      await _processImage(selectedImage);
    }

    setState(() {
      _isProcessing = false;
    });
  }

  Future<void> _processImage(XFile image) async {
    try {
      final inputImage = InputImage.fromFilePath(image.path);
      final faceDetector = GoogleMlKit.vision.faceDetector(
        FaceDetectorOptions(
          enableClassification: true,
          enableLandmarks: true,
          enableContours: true,
          performanceMode: FaceDetectorMode.accurate,
        ),
      );

      final List<Face> faces = await faceDetector.processImage(inputImage);

      if (faces.isEmpty) {
        setState(() {
          _resultText = 'No faces detected. Please try again with a clearer photo.';
        });
        return;
      }

      for (Face face in faces) {
        double genderScore = 0.0;
        int featureCount = 0;

        final leftEye = face.landmarks[FaceLandmarkType.leftEye];
        final rightEye = face.landmarks[FaceLandmarkType.rightEye];
        final noseBase = face.landmarks[FaceLandmarkType.noseBase];
        final bottomMouth = face.landmarks[FaceLandmarkType.bottomMouth];

        if (leftEye != null && rightEye != null && noseBase != null && bottomMouth != null) {
          int eyeDistance = (leftEye.position.x - rightEye.position.x).abs();
          double faceWidth = face.boundingBox.width.toDouble();
          double eyeToFaceWidthRatio = eyeDistance / faceWidth;
          
          double jawWidth = face.boundingBox.width;
          double faceHeight = face.boundingBox.height;
          double jawToHeightRatio = jawWidth / faceHeight;

          int noseToMouthDistance = (bottomMouth.position.y - noseBase.position.y).abs();
          double noseToMouthRatio = noseToMouthDistance / faceHeight;

          if (eyeToFaceWidthRatio > 0.30) {
            genderScore += 3.0;
          } else {
            genderScore -= 2.0;
          }
          featureCount++;

          if (jawToHeightRatio > 0.78) {
            genderScore += 3.5;
          } else {
            genderScore -= 2.0;
          }
          featureCount++;

          if (noseToMouthRatio > 0.25) {
            genderScore += 2.0;
          } else {
            genderScore -= 1.5;
          }
          featureCount++;
        }

        if (face.smilingProbability != null) {
          if (face.smilingProbability! > 0.7) {
            genderScore -= 0.3;
          }
          featureCount++;
        }

        double normalizedScore = ((genderScore / featureCount) + 4) / 8;
        normalizedScore = normalizedScore.clamp(0.0, 1.0);

        final String gender = normalizedScore > 0.52 ? 'Male' : 'Female';
        final double confidence = normalizedScore > 0.5 ? 
            normalizedScore * 100 : 
            (1 - normalizedScore) * 100;

        String ageRange = 'Unknown';
        final double faceRatio = face.boundingBox.height / face.boundingBox.width;

        if (faceRatio < 1.15) {
          ageRange = '50+';
        } else if (faceRatio < 1.25) {
          ageRange = '35-50';
        } else if (faceRatio < 1.35) {
          ageRange = '25-35';
        } else if (faceRatio < 1.45) {
          ageRange = '18-25';
        } else {
          ageRange = 'Under 18';
        }

        String hairDescription = 'Unknown';
        final faceContours = face.contours;

        if (faceContours[FaceContourType.face] != null) {
          final faceContour = faceContours[FaceContourType.face]!;
          final topPoint = faceContour.points.reduce((a, b) => a.y < b.y ? a : b);
          final foreheadHeight = noseBase!.position.y - topPoint.y;
          final foreheadToFaceRatio = foreheadHeight / face.boundingBox.height;

          if (foreheadToFaceRatio > 0.35) {
            hairDescription = 'Receding hairline or high forehead';
          } else if (foreheadToFaceRatio < 0.25) {
            hairDescription = 'Low hairline';
          } else {
            hairDescription = 'Average hairline';
          }
        }

        setState(() {
          _resultText = 'Predicted Gender: $gender\n'
              'Estimated Age Range: $ageRange\n'
              'Hair Analysis: $hairDescription\n'
              '(Confidence Level: ${(confidence).toStringAsFixed(1)}%)';
        });
      }

      await faceDetector.close();
    } catch (e) {
      setState(() {
        _resultText = 'Error processing image: ${e.toString()}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1A237E),
            Color(0xFF4A148C),
            Color(0xFF311B92),
            Color(0xFF0D47A1),
          ],
          stops: [0.1, 0.4, 0.7, 0.9],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          title: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.face_retouching_natural,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'AI Face Analyzer',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 24,
                  letterSpacing: 0.5,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          elevation: 0,
          centerTitle: true,
          backgroundColor: Colors.transparent,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
              child: Column(
                children: [
                  if (_image != null)
                    Image.file(File(_image!.path)),
                  const SizedBox(height: 30),
                  if (_isProcessing)
                    CircularProgressIndicator(),
                  if (_resultText.isNotEmpty)
                    Text(_resultText, style: const TextStyle(fontSize: 18, color: Colors.white)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton(
                        onPressed: _isProcessing ? null : () => _getImage(ImageSource.camera),
                        child: Text("Take Photo"),
                      ),
                      ElevatedButton(
                        onPressed: _isProcessing ? null : () => _getImage(ImageSource.gallery),
                        child: Text("Gallery"),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
