import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:confetti/confetti.dart';
import 'package:animated_text_kit/animated_text_kit.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';
import 'dart:math' as math;

import '../utils/app_localizations.dart';
import '../utils/measurement_data.dart';
import '../utils/tts_helper.dart';

class GameScreen extends StatefulWidget {
  final String? initialMode;
  
  const GameScreen({super.key, this.initialMode});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  final AudioPlayer _audioPlayer = AudioPlayer();
  final FlutterTts _flutterTts = FlutterTts();
  
  String _currentMode = 'learn';
  
  bool _ttsInitialized = false;
  
  // Game animation controllers
  late AnimationController _characterController;
  late AnimationController _starController;
  late AnimationController _celebrationController;
  late AnimationController _objectFloatController;
  late AnimationController _particleController;
  late Animation<double> _starScale;
  late Animation<double> _celebrationRotation;
  late Animation<double> _floatAnimation;
  
  double _characterProgress = 0.0; // 0.0 to 1.0
  bool _showStar = false;
  bool _isAnimating = false;
  
  // Drag-and-Drop Matching Game state
  final math.Random _random = math.Random();
  List<MeasurementObject> _objects = [];
  List<MeasurementCard> _cards = [];
  MeasurementCard? _draggedCard;
  int _matchesFound = 0;
  int _totalMatches = 0;
  bool _gameComplete = false;
  int _score = 0;
  late ConfettiController _confettiController;
  
  Future<void> _initializeTts() async {
    try {
      await _flutterTts.setLanguage("en-US");
      await _flutterTts.setSpeechRate(0.5);
      await _flutterTts.setVolume(1.0);
      await _flutterTts.setPitch(1.0);
      _ttsInitialized = true;
    } catch (e) {
      print('TTS initialization error: $e');
      _ttsInitialized = false;
    }
  }
  
  bool _isSpeaking = false;
  
  Future<void> _speak(String text, {String? language}) async {
    if (_isSpeaking) return; // Prevent multiple simultaneous calls
    
    try {
      _isSpeaking = true;
      
      // Try web SpeechSynthesis first (more reliable on web)
      await TtsHelper.speak(text, language: language);
      
      // Wait a bit before allowing next speech
      await Future.delayed(const Duration(milliseconds: 100));
    } catch (e) {
      // Silently fail - TTS is optional
    } finally {
      _isSpeaking = false;
    }
  }
  
  Future<void> _speakUnit(double value, MeasurementUnit unit, AppLocalizations localizations) async {
    final unitName = localizations.isEnglish ? unit.nameEn : unit.nameEs;
    // Handle pluralization
    String pluralUnit;
    if (value == 1.0) {
      pluralUnit = unitName;
    } else {
      // Simple pluralization rules
      if (localizations.isEnglish) {
        if (unitName.endsWith('y')) {
          pluralUnit = unitName.substring(0, unitName.length - 1) + 'ies';
        } else if (unitName.endsWith('s') || unitName.endsWith('x') || unitName.endsWith('z') || 
                   unitName.endsWith('ch') || unitName.endsWith('sh')) {
          pluralUnit = unitName + 'es';
        } else {
          pluralUnit = unitName + 's';
        }
      } else {
        // Spanish pluralization
        if (unitName.endsWith('o')) {
          pluralUnit = unitName.substring(0, unitName.length - 1) + 'os';
        } else if (unitName.endsWith('a')) {
          pluralUnit = unitName.substring(0, unitName.length - 1) + 'as';
        } else {
          pluralUnit = unitName + 's';
        }
      }
    }
    final valueText = value.toStringAsFixed(value == value.roundToDouble() ? 0 : 2);
    final text = '$valueText $pluralUnit';
    await _speak(text, language: localizations.isEnglish ? 'en' : 'es');
  }
  
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Rebuild when locale changes
    if (_currentMode == 'practice') {
      _validatePracticeUnits();
    }
  }
  
  // Game mode variables (legacy - may not be used)
  int _level = 1;
  int _currentRound = 0;
  int _totalRounds = 10;
  
  // Treasure Gate Adventure game state
  List<Treasure> _treasures = [];
  Gate? _currentGate;
  List<Treasure> _collectedTreasures = [];
  bool _gateOpen = false;
  bool _roundComplete = false;
  
  // Practice mode variables
  final TextEditingController _practiceValueController = TextEditingController(text: '100');
  String _practiceFromUnit = 'cm';
  String _practiceToUnit = 'm';
  double _practiceResult = 1.0;
  bool _showSteps = false;
  
  // Validate and fix unit values on initialization
  void _validatePracticeUnits() {
    final units = MeasurementData.getAllUnits();
    final unitSymbols = units.map((u) => u.symbol).toSet();
    
    // Fix from unit if invalid
    if (!unitSymbols.contains(_practiceFromUnit)) {
      _practiceFromUnit = 'cm';
    }
    
    // Fix to unit if invalid
    if (!unitSymbols.contains(_practiceToUnit) || _practiceToUnit == _practiceFromUnit) {
      _practiceToUnit = units.firstWhere((u) => u.symbol != _practiceFromUnit).symbol;
    }
  }

  @override
  void initState() {
    super.initState();
    _initializeTts();
    _validatePracticeUnits();
    
    // Initialize animation controllers
    _characterController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _starController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _celebrationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _objectFloatController = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    )..repeat();
    _particleController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    
    // Confetti controller
    _confettiController = ConfettiController(duration: const Duration(seconds: 3));
    
    // Object floating animation
    _objectFloatController.addListener(() {
      if (mounted) {
        setState(() {}); // Update animations
      }
    });
    
    _starScale = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _starController, curve: Curves.elasticOut),
    );
    _celebrationRotation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _celebrationController, curve: Curves.easeInOut),
    );
    _floatAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _objectFloatController, curve: Curves.easeInOut),
    );
    
    if (widget.initialMode != null) {
      _currentMode = widget.initialMode!;
    }
    if (_currentMode == 'quiz') {
      // Will generate in build method
    } else if (_currentMode == 'practice') {
      _updatePracticeConversion();
    }
    _practiceValueController.addListener(_onPracticeValueChanged);
  }

  @override
  void dispose() {
    _characterController.dispose();
    _starController.dispose();
    _celebrationController.dispose();
    _objectFloatController.dispose();
    _particleController.dispose();
    _confettiController.dispose();
    _audioPlayer.dispose();
    _practiceValueController.dispose();
    _flutterTts.stop();
    super.dispose();
  }

  void _onPracticeValueChanged() {
    final value = double.tryParse(_practiceValueController.text) ?? 100;
    setState(() {
      _practiceFromValue = value;
      _updatePracticeConversion();
    });
  }

  void _updatePracticeConversion() {
    final fromUnit = MeasurementData.getUnitBySymbol(_practiceFromUnit);
    final toUnit = MeasurementData.getUnitBySymbol(_practiceToUnit);
    if (fromUnit != null && toUnit != null) {
      final value = double.tryParse(_practiceValueController.text) ?? 100;
      setState(() {
        _practiceResult = MeasurementData.convert(value, fromUnit.symbol, toUnit.symbol);
      });
    }
  }

  double _practiceFromValue = 100;

  void _generateNewRound() {
    final units = MeasurementData.getAllUnits();
    
    // Reset game state
    _objects.clear();
    _cards.clear();
    _draggedCard = null;
    _matchesFound = 0;
    _gameComplete = false;
    _score = 0;
    
    // Visual objects with their realistic measurements - multiple unit options
    final objectTypes = [
      {
        'emoji': '📏', 
        'name': 'Ruler',
        'units': [
          {'symbol': 'cm', 'value': (20.0 + _random.nextInt(20))}, // 20-40 cm
          {'symbol': 'in', 'value': (8.0 + _random.nextInt(8))}, // 8-16 inches
        ],
      },
      {
        'emoji': '⚽', 
        'name': 'Ball',
        'units': [
          {'symbol': 'cm', 'value': (15.0 + _random.nextInt(10))}, // 15-25 cm
          {'symbol': 'in', 'value': (6.0 + _random.nextInt(4))}, // 6-10 inches
        ],
      },
      {
        'emoji': '📚', 
        'name': 'Book',
        'units': [
          {'symbol': 'cm', 'value': (20.0 + _random.nextInt(15))}, // 20-35 cm
          {'symbol': 'in', 'value': (8.0 + _random.nextInt(6))}, // 8-14 inches
        ],
      },
      {
        'emoji': '🚗', 
        'name': 'Car',
        'units': [
          {'symbol': 'm', 'value': (3.0 + _random.nextInt(3))}, // 3-6 m
          {'symbol': 'ft', 'value': (10.0 + _random.nextInt(10))}, // 10-20 feet
          {'symbol': 'yd', 'value': (3.0 + _random.nextInt(4))}, // 3-7 yards
        ],
      },
      {
        'emoji': '🍎', 
        'name': 'Apple',
        'units': [
          {'symbol': 'cm', 'value': (6.0 + _random.nextInt(4))}, // 6-10 cm
          {'symbol': 'in', 'value': (2.0 + _random.nextInt(2))}, // 2-4 inches
        ],
      },
      {
        'emoji': '🏠', 
        'name': 'House',
        'units': [
          {'symbol': 'm', 'value': (8.0 + _random.nextInt(7))}, // 8-15 m
          {'symbol': 'ft', 'value': (25.0 + _random.nextInt(20))}, // 25-45 feet
          {'symbol': 'yd', 'value': (8.0 + _random.nextInt(7))}, // 8-15 yards
        ],
      },
      {
        'emoji': '🚛', 
        'name': 'Truck',
        'units': [
          {'symbol': 'm', 'value': (5.0 + _random.nextInt(5))}, // 5-10 m
          {'symbol': 'ft', 'value': (15.0 + _random.nextInt(15))}, // 15-30 feet
          {'symbol': 'yd', 'value': (5.0 + _random.nextInt(5))}, // 5-10 yards
        ],
      },
      {
        'emoji': '🛣️', 
        'name': 'Road',
        'units': [
          {'symbol': 'km', 'value': (1.0 + _random.nextInt(4))}, // 1-5 km
          {'symbol': 'm', 'value': (500.0 + _random.nextInt(500))}, // 500-1000 m
          {'symbol': 'yd', 'value': (500.0 + _random.nextInt(500))}, // 500-1000 yards
        ],
      },
      {
        'emoji': '🏃', 
        'name': 'Running Track',
        'units': [
          {'symbol': 'm', 'value': (100.0 + _random.nextInt(100))}, // 100-200 m
          {'symbol': 'yd', 'value': (100.0 + _random.nextInt(100))}, // 100-200 yards
          {'symbol': 'ft', 'value': (300.0 + _random.nextInt(300))}, // 300-600 feet
        ],
      },
      {
        'emoji': '🌳', 
        'name': 'Tree',
        'units': [
          {'symbol': 'm', 'value': (5.0 + _random.nextInt(10))}, // 5-15 m
          {'symbol': 'ft', 'value': (15.0 + _random.nextInt(30))}, // 15-45 feet
          {'symbol': 'yd', 'value': (5.0 + _random.nextInt(10))}, // 5-15 yards
        ],
      },
    ];
    
    // Create 6 objects with realistic measurements from expanded list
    for (int i = 0; i < 6; i++) {
      final objectType = objectTypes[i % objectTypes.length];
      final unitOptions = objectType['units'] as List<Map<String, dynamic>>;
      
      // Randomly choose one of the available units for this object
      final selectedUnit = unitOptions[_random.nextInt(unitOptions.length)];
      final unitSymbol = selectedUnit['symbol'] as String;
      final value = (selectedUnit['value'] as num).toDouble();
      
      // Find the unit object
      final unit = units.firstWhere(
        (u) => u.symbol == unitSymbol,
        orElse: () => units.first,
      );
      
      _objects.add(MeasurementObject(
        id: i,
        emoji: objectType['emoji'] as String,
        name: objectType['name'] as String,
        value: value,
        unit: unit,
        isMatched: false,
      ));
    }
    
    // Create measurement cards (some correct, some distractors)
    final correctCards = _objects.map((obj) => MeasurementCard(
      id: 'card_${obj.id}',
      value: obj.value,
      unit: obj.unit,
      isCorrect: true,
      matchedObjectId: obj.id,
      isMatched: false,
    )).toList();
    
    // Add some wrong cards as distractors
    for (int i = 0; i < 3; i++) {
      final wrongUnit = units[_random.nextInt(units.length)];
      final wrongValue = (1 + _random.nextInt(10)).toDouble();
      correctCards.add(MeasurementCard(
        id: 'wrong_$i',
        value: wrongValue,
        unit: wrongUnit,
        isCorrect: false,
        matchedObjectId: -1,
        isMatched: false,
      ));
    }
    
    _cards = correctCards;
    _cards.shuffle(_random);
    _totalMatches = _objects.length;
    
    print('Generated ${_objects.length} objects and ${_cards.length} cards');
    print('First object: ${_objects.isNotEmpty ? "${_objects.first.name} - ${_objects.first.value} ${_objects.first.unit.symbol}" : "none"}');
    print('First card: ${_cards.isNotEmpty ? "${_cards.first.value} ${_cards.first.unit.symbol}" : "none"}');
    
    // Force rebuild
    if (mounted) {
      setState(() {});
    }
  }
  
  void _onCardDropped(MeasurementCard card, MeasurementObject object) {
    if (card.isMatched || object.isMatched || _gameComplete) return;
    
    setState(() {
      if (card.matchedObjectId == object.id) {
        // Correct match!
        card.isMatched = true;
        object.isMatched = true;
        _matchesFound++;
        _score += 20;
        _playCorrectSound();
        final localizations = AppLocalizations.of(context);
        _speakUnit(card.value, card.unit, localizations);
        
        if (_matchesFound >= _totalMatches) {
          _gameComplete = true;
          _confettiController.play();
        }
      } else {
        // Wrong match
        _playWrongSound();
      }
      _draggedCard = null;
    });
  }

  void _showGameOver() {
    // Handle game over
  }

  void _playCorrectSound() async {
    try {
      await _audioPlayer.play(AssetSource('sounds/correct.mp3'));
    } catch (e) {
      // Handle audio error gracefully
    }
  }

  void _playWrongSound() async {
    try {
      await _audioPlayer.play(AssetSource('sounds/wrong.mp3'));
    } catch (e) {
      // Handle audio error gracefully
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF6B46C1),
              Color(0xFF8B5CF6),
              Color(0xFFA78BFA),
              Color(0xFFC4B5FD),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header with back button and mode selector
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Icon(Icons.arrow_back, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _buildModeSelector(localizations),
                  ],
                ),
              ),
              
              // Scrollable content
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: _buildModeContent(localizations),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModeSelector(AppLocalizations localizations) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _buildModeButton('learn', '📚 ${localizations.isEnglish ? "Learn" : "Aprender"}', localizations),
        _buildModeButton('practice', '🛠️ ${localizations.isEnglish ? "Practice" : "Practicar"}', localizations),
        _buildModeButton('quiz', '🎮 ${localizations.isEnglish ? "Game" : "Juego"}', localizations),
      ],
    );
  }

  Widget _buildModeButton(String mode, String label, AppLocalizations localizations) {
    final isActive = _currentMode == mode;
    return GestureDetector(
      onTap: () {
        setState(() {
          _currentMode = mode;
          if (mode == 'quiz') {
            // Will generate when widget builds
          } else if (mode == 'practice') {
            _updatePracticeConversion();
          }
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: isActive ? Color(0xFF8B5CF6) : Colors.white.withOpacity(0.2),
          borderRadius: BorderRadius.circular(25),
          border: Border.all(
            color: isActive ? Colors.white : Colors.white.withOpacity(0.3),
            width: 2,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildModeContent(AppLocalizations localizations) {
    switch (_currentMode) {
      case 'learn':
        return _buildLearnMode(localizations);
      case 'practice':
        return _buildPracticeMode(localizations);
      case 'quiz':
        return _buildQuizMode(localizations);
      default:
        return _buildLearnMode(localizations);
    }
  }

  Widget _buildLearnMode(AppLocalizations localizations) {
    return SingleChildScrollView(
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          localizations.isEnglish ? 'Learn About Measurements' : 'Aprende Sobre Medidas',
          style: GoogleFonts.fredoka(
            color: Colors.white,
            fontSize: 32,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          localizations.isEnglish 
            ? 'Explore each measurement system and understand how they work!'
            : '¡Explora cada sistema de medidas y entiende cómo funcionan!',
          style: GoogleFonts.comicNeue(
            color: Colors.white.withOpacity(0.9),
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 30),
        
        // System Overview
        _buildSystemOverview(localizations),
        const SizedBox(height: 30),
        
        // Measurement Cards
        Text(
          localizations.isEnglish ? 'Measurement Units' : 'Unidades de Medida',
          style: GoogleFonts.fredoka(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 15),
        ...MeasurementData.getAllUnits().map((unit) => 
          _buildExpandableUnitCard(unit, localizations)
        ).toList(),
        const SizedBox(height: 30),
        
        // Comparison Tool
        _buildComparisonTool(localizations),
        const SizedBox(height: 30),
        
        // Fun Facts
        _buildFunFactsSection(localizations),
        const SizedBox(height: 20),
      ],
      ),
    );
  }

  Widget _buildSystemOverview(AppLocalizations localizations) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          localizations.isEnglish ? 'Two Main Measurement Systems' : 'Dos Sistemas Principales de Medidas',
          style: GoogleFonts.fredoka(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: _buildSystemCard(
                '📏 ${localizations.isEnglish ? "Metric System" : "Sistema Métrico"}',
                localizations.isEnglish 
                  ? 'Used worldwide, based on powers of 10. Easy to convert!'
                  : 'Usado mundialmente, basado en potencias de 10. ¡Fácil de convertir!',
                MeasurementData.getMetricUnits(),
                Color(0xFF8B5CF6),
                localizations,
              ),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: _buildSystemCard(
                '🦶 ${localizations.isEnglish ? "Imperial System" : "Sistema Imperial"}',
                localizations.isEnglish 
                  ? 'Used in USA, based on historical measurements.'
                  : 'Usado en Estados Unidos, basado en medidas históricas.',
                MeasurementData.getImperialUnits(),
                Color(0xFFA78BFA),
                localizations,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSystemCard(String title, String description, List<MeasurementUnit> units, Color color, AppLocalizations localizations) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color,
            color.withOpacity(0.7),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
            title,
                  style: GoogleFonts.fredoka(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
          const SizedBox(height: 10),
                Text(
            description,
                  style: GoogleFonts.comicNeue(
              color: Colors.white.withOpacity(0.9),
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 15),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: units.map((unit) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Colors.white.withOpacity(0.25), Colors.white.withOpacity(0.15)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
                ),
                child: Text(
                  '${localizations.isEnglish ? unit.nameEn : unit.nameEs} (${unit.symbol})',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandableUnitCard(MeasurementUnit unit, AppLocalizations localizations) {
    return _ExpandableUnitCard(
      unit: unit, 
      localizations: localizations,
      onTap: () => _speakUnit(1.0, unit, localizations),
    );
  }

  Widget _buildComparisonTool(AppLocalizations localizations) {
    return _ComparisonToolWidget(
      localizations: localizations,
      onSpeakUnit: (value, unit) => _speakUnit(value, unit, localizations),
    );
  }

  Widget _buildFunFactsSection(AppLocalizations localizations) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
                Text(
          localizations.isEnglish ? 'Fun Measurement Facts!' : '¡Datos Divertidos sobre Medidas!',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 20),
        ..._getFunFacts(localizations).map((fact) => _buildFactCard(fact['title']!, fact['fact']!)).toList(),
      ],
    );
  }

  List<Map<String, String>> _getFunFacts(AppLocalizations localizations) {
    if (localizations.isEnglish) {
      return [
        {
          'title': 'Metric System',
          'fact': 'The metric system is used by 95% of the world\'s population! Only the USA, Liberia, and Myanmar still primarily use imperial units.'
        },
        {
          'title': 'Meter History',
          'fact': 'The meter was originally defined as one ten-millionth of the distance from the North Pole to the Equator through Paris.'
        },
        {
          'title': 'Foot Origin',
          'fact': 'The foot was originally based on the length of a human foot, but it varied between different countries until it was standardized.'
        },
        {
          'title': 'Centimeter Precision',
          'fact': 'A centimeter is about the width of a fingernail, making it perfect for measuring small objects like pencils and phones.'
        },
        {
          'title': 'Kilometer Scale',
          'fact': 'A kilometer is about the distance you can walk in 12-15 minutes at a normal pace.'
        },
        {
          'title': 'Inch Measurement',
          'fact': 'An inch is about the length of your thumb from the tip to the first joint.'
        },
      ];
    } else {
      return [
        {
          'title': 'Sistema Métrico',
          'fact': '¡El sistema métrico es usado por el 95% de la población mundial! Solo Estados Unidos, Liberia y Myanmar siguen usando principalmente unidades imperiales.'
        },
        {
          'title': 'Historia del Metro',
          'fact': 'El metro se definió originalmente como una diez millonésima parte de la distancia del Polo Norte al Ecuador a través de París.'
        },
        {
          'title': 'Origen del Pie',
          'fact': 'El pie se basó originalmente en la longitud de un pie humano, pero variaba entre diferentes países hasta que se estandarizó.'
        },
        {
          'title': 'Precisión del Centímetro',
          'fact': 'Un centímetro es aproximadamente el ancho de una uña, lo que lo hace perfecto para medir objetos pequeños como lápices y teléfonos.'
        },
        {
          'title': 'Escala del Kilómetro',
          'fact': 'Un kilómetro es aproximadamente la distancia que puedes caminar en 12-15 minutos a un ritmo normal.'
        },
        {
          'title': 'Medida de Pulgada',
          'fact': 'Una pulgada es aproximadamente la longitud de tu pulgar desde la punta hasta la primera articulación.'
        },
      ];
    }
  }

  Widget _buildFactCard(String title, String fact) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFA78BFA), Color(0xFF8B5CF6)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
                Text(
            title,
            style: GoogleFonts.fredoka(
              color: Color(0xFFFFD700),
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
                Text(
            fact,
                  style: GoogleFonts.comicNeue(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 15,
              height: 1.4,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPracticeMode(AppLocalizations localizations) {
    // Validate units before building
    _validatePracticeUnits();
    
    final units = MeasurementData.getAllUnits();
    
    // Get valid symbols - ensure current values are valid
    final allSymbols = units.map((u) => u.symbol).toList();
    var validFromUnit = _practiceFromUnit;
    var validToUnit = _practiceToUnit;
    
    if (!allSymbols.contains(validFromUnit)) {
      validFromUnit = 'cm';
      _practiceFromUnit = 'cm';
    }
    if (!allSymbols.contains(validToUnit) || validToUnit == validFromUnit) {
      validToUnit = validFromUnit == 'cm' ? 'm' : 'cm';
      _practiceToUnit = validToUnit;
    }
    
    // Create dropdown items with guaranteed unique values
    final fromUnitItems = allSymbols.map((symbol) {
      final unit = units.firstWhere((u) => u.symbol == symbol);
      return DropdownMenuItem<String>(
        key: ValueKey('from_$symbol'),
        value: symbol,
        child: Text(
          '${localizations.isEnglish ? unit.nameEn : unit.nameEs} ($symbol)',
          style: const TextStyle(color: Colors.white),
        ),
      );
    }).toList();
    
    final toUnitItems = allSymbols.where((s) => s != validFromUnit).map((symbol) {
      final unit = units.firstWhere((u) => u.symbol == symbol);
      return DropdownMenuItem<String>(
        key: ValueKey('to_$symbol'),
        value: symbol,
        child: Text(
          '${localizations.isEnglish ? unit.nameEn : unit.nameEs} ($symbol)',
          style: const TextStyle(color: Colors.white),
        ),
      );
    }).toList();
    
    return SingleChildScrollView(
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          localizations.isEnglish ? 'Practice Conversions' : 'Practica Conversiones',
          style: GoogleFonts.fredoka(
            color: Colors.white,
            fontSize: 32,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 30),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF8B5CF6), Color(0xFF6B46C1)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 10,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Column(
            children: [
              // Input row
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _practiceValueController,
                      style: const TextStyle(color: Colors.white, fontSize: 18),
                      decoration: InputDecoration(
                        labelText: localizations.isEnglish ? 'Value' : 'Valor',
                        labelStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                        filled: true,
                        fillColor: Colors.white.withOpacity(0.15),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: const BorderSide(color: Colors.white, width: 2),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: const BorderSide(color: Colors.white, width: 2),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: const BorderSide(color: Color(0xFFFFD700), width: 2),
                        ),
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white54),
                      ),
                      child: fromUnitItems.isEmpty 
                        ? const SizedBox(height: 48)
                        : DropdownButton<String>(
                            value: validFromUnit,
                            isExpanded: true,
                            dropdownColor: const Color(0xFF6B46C1),
                            style: const TextStyle(color: Colors.white),
                            underline: const SizedBox(),
                            items: fromUnitItems,
                            onChanged: (value) {
                              if (value != null && value != _practiceFromUnit && allSymbols.contains(value) && value != _practiceToUnit) {
                                setState(() {
                                  _practiceFromUnit = value;
                                  _updatePracticeConversion();
                                });
                              }
                            },
                          ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Text(
                '=',
                style: TextStyle(color: Colors.white, fontSize: 30),
              ),
              const SizedBox(height: 20),
              // Output row with TTS
              GestureDetector(
                onTap: () {
                  final toUnit = MeasurementData.getUnitBySymbol(_practiceToUnit);
                  if (toUnit != null) {
                    _speakUnit(_practiceResult, toUnit, localizations);
                  }
                },
                child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFA78BFA), Color(0xFF8B5CF6)],
                        ),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.2),
                            blurRadius: 8,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                        '${_practiceResult.toStringAsFixed(4)} $_practiceToUnit',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                            ),
                            const SizedBox(width: 10),
                            const Icon(Icons.volume_up, color: Colors.white, size: 20),
                          ],
                      ),
                    ),
                  ),
                ],
                ),
              ),
              const SizedBox(height: 20),
              // To unit selector
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white54),
                ),
                child: toUnitItems.isEmpty
                  ? const SizedBox(height: 48)
                  : DropdownButton<String>(
                      value: toUnitItems.any((item) => item.value == validToUnit) ? validToUnit : toUnitItems.first.value,
                      isExpanded: true,
                      dropdownColor: const Color(0xFF2E5B8A),
                      style: const TextStyle(color: Colors.white),
                      underline: const SizedBox(),
                      items: toUnitItems,
                      onChanged: (value) {
                        if (value != null && value != _practiceToUnit && value != _practiceFromUnit && toUnitItems.any((item) => item.value == value)) {
                          setState(() {
                            _practiceToUnit = value;
                            _updatePracticeConversion();
                          });
                        }
                      },
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        
        // Step-by-Step Explanation
        GestureDetector(
          onTap: () {
            setState(() {
              _showSteps = !_showSteps;
            });
          },
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFA78BFA), Color(0xFF8B5CF6)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.3),
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  localizations.isEnglish ? 'Step-by-Step Conversion' : 'Conversión Paso a Paso',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Icon(
                  _showSteps ? Icons.expand_less : Icons.expand_more,
                  color: Colors.white,
                ),
              ],
            ),
          ),
        ),
        if (_showSteps) _buildStepByStepExplanation(localizations),
        const SizedBox(height: 20),
        
        // Visual Comparison
        _buildVisualComparison(localizations),
        const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildStepByStepExplanation(AppLocalizations localizations) {
    final fromUnit = MeasurementData.getUnitBySymbol(_practiceFromUnit);
    final toUnit = MeasurementData.getUnitBySymbol(_practiceToUnit);
    if (fromUnit == null || toUnit == null) return const SizedBox();
    
    final value = double.tryParse(_practiceValueController.text) ?? 100.0;
    final meters = value * fromUnit.conversionToMeter;
    final result = meters / toUnit.conversionToMeter;
    
    return Container(
      margin: const EdgeInsets.only(top: 15),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFA78BFA), Color(0xFF8B5CF6)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFFD700), width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
      children: [
          _buildStep(
            '1',
            localizations.isEnglish 
              ? 'Convert ${value.toStringAsFixed(2)} ${fromUnit.symbol} to meters'
              : 'Convertir ${value.toStringAsFixed(2)} ${fromUnit.symbol} a metros',
            '${value.toStringAsFixed(2)} ${fromUnit.symbol} × ${fromUnit.conversionToMeter} = ${meters.toStringAsFixed(4)} m',
            localizations,
          ),
          const SizedBox(height: 15),
          _buildStep(
            '2',
            localizations.isEnglish 
              ? 'Convert meters to ${toUnit.symbol}'
              : 'Convertir metros a ${toUnit.symbol}',
            '${meters.toStringAsFixed(4)} m ÷ ${toUnit.conversionToMeter} = ${result.toStringAsFixed(4)} ${toUnit.symbol}',
            localizations,
          ),
        ],
      ),
    );
  }
  
  Widget _buildStep(String stepNum, String title, String calculation, AppLocalizations localizations) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: const Color(0xFFFFD700),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              stepNum,
              style: const TextStyle(
                color: Color(0xFF8B5CF6),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(width: 15),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.fredoka(
                  color: Color(0xFFFFD700),
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                calculation,
                style: GoogleFonts.comicNeue(
                  color: Colors.white.withOpacity(0.9),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
  
  Widget _buildVisualComparison(AppLocalizations localizations) {
    final fromUnit = MeasurementData.getUnitBySymbol(_practiceFromUnit);
    final toUnit = MeasurementData.getUnitBySymbol(_practiceToUnit);
    if (fromUnit == null || toUnit == null) return const SizedBox();
    
    final value = double.tryParse(_practiceValueController.text) ?? 100.0;
    final result = _practiceResult;
    
    // Normalize for visual display (use percentage of max)
    final maxValue = value > result ? value : result;
    final fromWidth = (value / maxValue).clamp(0.1, 1.0);
    final toWidth = (result / maxValue).clamp(0.1, 1.0);
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Text(
            localizations.isEnglish ? 'Visual Comparison' : 'Comparación Visual',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          // From unit bar
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${value.toStringAsFixed(2)} ${fromUnit.symbol}',
                    style: GoogleFonts.comicNeue(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                  GestureDetector(
                    onTap: () => _speakUnit(value, fromUnit, localizations),
                    child: const Icon(Icons.volume_up, color: Colors.white, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                height: 40,
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: Colors.white.withOpacity(0.2),
                ),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: fromWidth,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF8B5CF6), Color(0xFF6B46C1)],
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            '=',
            style: GoogleFonts.fredoka(color: Color(0xFFFFD700), fontSize: 32, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          // To unit bar
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${result.toStringAsFixed(2)} ${toUnit.symbol}',
                    style: GoogleFonts.comicNeue(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                  GestureDetector(
                    onTap: () => _speakUnit(result, toUnit, localizations),
                    child: const Icon(Icons.volume_up, color: Colors.white, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                height: 40,
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: Colors.white.withOpacity(0.2),
                ),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: toWidth,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFA78BFA), Color(0xFF8B5CF6)],
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            localizations.isEnglish 
              ? 'These represent the SAME length in different units!'
              : '¡Estas representan la MISMA longitud en diferentes unidades!',
            style: TextStyle(
              color: Colors.white.withOpacity(0.8),
              fontSize: 14,
              fontStyle: FontStyle.italic,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildQuizMode(AppLocalizations localizations) {
    // Generate new game if needed - do it immediately and trigger rebuild
    if (_objects.isEmpty && _cards.isEmpty) {
      // Generate immediately
      _generateNewRound();
      // Then trigger rebuild
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {});
        }
      });
    }
    
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF6B46C1),
            Color(0xFF8B5CF6),
            Color(0xFFA78BFA),
            Color(0xFFC4B5FD),
          ],
        ),
      ),
      child: Stack(
        children: [
          // Main content
          SingleChildScrollView(
            child: Column(
              children: [
                // Game title
                Text(
                  localizations.isEnglish ? 'Drag & Match!' : '¡Arrastra y Empareja!',
                  style: GoogleFonts.fredoka(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    shadows: [
                      Shadow(
                        color: Colors.black.withOpacity(0.5),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  localizations.isEnglish 
                    ? 'Drag measurement cards to match the objects!'
                    : '¡Arrastra las tarjetas para emparejar los objetos!',
                  style: GoogleFonts.fredoka(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 16,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 15),
                
                // Score and progress
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: Colors.white.withOpacity(0.3), width: 2),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Text(
                        '⭐ ${localizations.isEnglish ? "Score" : "Puntos"}: $_score',
                        style: GoogleFonts.fredoka(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '✓ $_matchesFound / $_totalMatches',
                        style: GoogleFonts.fredoka(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 15),
                
                // Objects and cards area
                SizedBox(
                  height: MediaQuery.of(context).size.height * 0.6,
                  child: _objects.isEmpty || _cards.isEmpty
                    ? Center(
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : SingleChildScrollView(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Left side: Objects
                            Expanded(
                              flex: 1,
                              child: Container(
                                margin: const EdgeInsets.all(10),
                                padding: const EdgeInsets.all(15),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: Colors.white.withOpacity(0.3), width: 2),
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      localizations.isEnglish ? 'Objects' : 'Objetos',
                                      style: GoogleFonts.fredoka(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    SizedBox(
                                      height: MediaQuery.of(context).size.height * 0.5,
                                      child: SingleChildScrollView(
                                        child: Column(
                                          children: _objects.map((obj) => _buildObject(obj, localizations)).toList(),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            
                            // Right side: Draggable cards
                            Expanded(
                              flex: 1,
                              child: Container(
                                margin: const EdgeInsets.all(10),
                                padding: const EdgeInsets.all(15),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: Colors.white.withOpacity(0.3), width: 2),
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      localizations.isEnglish ? 'Drag Cards Here' : 'Arrastra Tarjetas',
                                      style: GoogleFonts.fredoka(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    SizedBox(
                                      height: MediaQuery.of(context).size.height * 0.5,
                                      child: SingleChildScrollView(
                                        child: GridView.builder(
                                          shrinkWrap: true,
                                          physics: const NeverScrollableScrollPhysics(),
                                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: 2,
                                            crossAxisSpacing: 10,
                                            mainAxisSpacing: 10,
                                            childAspectRatio: 0.9,
                                          ),
                                          itemCount: _cards.length,
                                          itemBuilder: (context, index) {
                                            if (_cards[index].isMatched) {
                                              return const SizedBox.shrink();
                                            }
                                            return _buildDraggableCard(_cards[index], localizations);
                                          },
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                ),
              ],
            ),
          ),
          
          // Game complete overlay
          if (_gameComplete)
            Container(
              color: Colors.black.withOpacity(0.7),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '🎉',
                      style: TextStyle(fontSize: 80),
                    ),
        const SizedBox(height: 20),
                    Text(
                      localizations.isEnglish ? 'Perfect Match!' : '¡Emparejaste Todo!',
                      style: GoogleFonts.fredoka(
                        color: Colors.white,
                        fontSize: 40,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${localizations.isEnglish ? "Score" : "Puntos"}: $_score',
                      style: GoogleFonts.fredoka(
                        color: Colors.yellow,
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 30),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _generateNewRound();
                        });
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.yellow,
                        padding: EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                      ),
                      child: Text(
                        localizations.isEnglish ? 'Play Again' : 'Jugar de Nuevo',
                        style: GoogleFonts.fredoka(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          
          // Confetti
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirection: math.pi / 2,
              maxBlastForce: 5,
              minBlastForce: 2,
              emissionFrequency: 0.05,
              numberOfParticles: 50,
              gravity: 0.1,
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildObject(MeasurementObject object, AppLocalizations localizations) {
    return DragTarget<MeasurementCard>(
      onAccept: (card) {
        _onCardDropped(card, object);
      },
      builder: (context, candidateData, rejectedData) {
        final isHighlighted = candidateData.isNotEmpty;
        return Container(
          margin: const EdgeInsets.only(bottom: 15),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            colors: object.isMatched
              ? [Colors.green.shade400, Colors.green.shade600]
              : isHighlighted
                ? [Color(0xFFC4B5FD), Color(0xFFA78BFA)]
                : [Color(0xFF8B5CF6), Color(0xFF6B46C1)],
            ),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: object.isMatched ? Colors.green : Colors.white,
              width: isHighlighted ? 4 : 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 10,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Row(
      children: [
              Text(
                object.emoji,
                style: const TextStyle(fontSize: 50),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                      object.name,
                      style: GoogleFonts.fredoka(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
                    const SizedBox(height: 5),
            Text(
                      '${object.value.toStringAsFixed(object.value == object.value.roundToDouble() ? 0 : 1)} ${object.unit.symbol}',
                      style: GoogleFonts.comicNeue(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
              ),
              if (object.isMatched)
                Icon(Icons.check_circle, color: Colors.white, size: 30),
            ],
          ),
        );
      },
    );
  }
  
  Widget _buildDraggableCard(MeasurementCard card, AppLocalizations localizations) {
    return Draggable<MeasurementCard>(
      data: card,
      feedback: Material(
        color: Colors.transparent,
        child: Transform.scale(
          scale: 1.1,
          child: Container(
            width: 120,
            height: 140,
      decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.pink.shade400, Colors.purple.shade600],
              ),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.5),
                  blurRadius: 15,
                  spreadRadius: 3,
                ),
              ],
            ),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    card.unit.emoji,
                    style: const TextStyle(fontSize: 40),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${card.value.toStringAsFixed(card.value == card.value.roundToDouble() ? 0 : 1)} ${card.unit.symbol}',
                    style: GoogleFonts.comicNeue(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      childWhenDragging: Container(
        decoration: BoxDecoration(
          color: Colors.grey.shade400,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.grey, width: 2),
        ),
        child: Center(
          child: Icon(Icons.drag_handle, size: 40, color: Colors.grey.shade700),
        ),
      ),
        child: Container(
          decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.pink.shade400, Colors.purple.shade600],
          ),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 8,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                card.unit.emoji,
                style: const TextStyle(fontSize: 35),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '${card.value.toStringAsFixed(card.value == card.value.roundToDouble() ? 0 : 1)} ${card.unit.symbol}',
                  style: GoogleFonts.fredoka(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

    
  Widget _buildGameHeader(AppLocalizations localizations) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white.withOpacity(0.3),
            Colors.white.withOpacity(0.15),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.4), width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
        Column(
          children: [
              Shimmer.fromColors(
                baseColor: Colors.yellow,
                highlightColor: Colors.white,
                child: const Text(
                  '⭐',
                  style: TextStyle(fontSize: 35),
                ),
              ),
            Text(
                '$_score',
                style: GoogleFonts.fredoka(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  shadows: [
                    Shadow(
                      color: Colors.black.withOpacity(0.5),
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Column(
            children: [
              const Text(
                '🎯',
                style: TextStyle(fontSize: 35),
              ),
              Text(
                '${localizations.isEnglish ? "Level" : "Nivel"} $_level',
                style: GoogleFonts.fredoka(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
                  shadows: [
                    Shadow(
                      color: Colors.black.withOpacity(0.5),
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Column(
            children: [
              const Text(
                '🏆',
                style: TextStyle(fontSize: 35),
            ),
            Text(
                '${_currentRound + 1}/$_totalRounds',
                style: GoogleFonts.fredoka(
                color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  shadows: [
                    Shadow(
                      color: Colors.black.withOpacity(0.5),
                      blurRadius: 4,
                    ),
                  ],
              ),
            ),
          ],
        ),
      ],
      ),
    ).animate().fadeIn(duration: 500.ms).scale();
  }

  Widget _buildGate(AppLocalizations localizations) {
    if (_currentGate == null) return const SizedBox();
    
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: _gateOpen
            ? [Colors.green.withOpacity(0.4), Colors.green.withOpacity(0.2)]
            : [Colors.orange.withOpacity(0.3), Colors.orange.withOpacity(0.15)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _gateOpen ? Colors.green : Colors.orange,
          width: 3,
        ),
        boxShadow: [
          BoxShadow(
            color: (_gateOpen ? Colors.green : Colors.orange).withOpacity(0.5),
            blurRadius: 15,
            spreadRadius: 3,
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _gateOpen ? '🚪✨' : '🎯',
            style: TextStyle(fontSize: _gateOpen ? 40 : 35),
          ),
          const SizedBox(width: 12),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                localizations.isEnglish
                  ? _gateOpen ? 'Gate Open! 🎉' : 'Find:'
                  : _gateOpen ? '¡Puerta Abierta! 🎉' : 'Encuentra:',
                style: GoogleFonts.fredoka(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              if (!_gateOpen) ...[
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
                    '${_currentGate!.requiredValue.toStringAsFixed(_currentGate!.requiredValue == _currentGate!.requiredValue.roundToDouble() ? 0 : 1)} ${_currentGate!.requiredUnit.symbol}',
        style: GoogleFonts.comicNeue(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 18,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGameInstructions(AppLocalizations localizations) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.yellow.withOpacity(0.2),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.yellow.withOpacity(0.5), width: 2),
      ),
      child: Text(
        localizations.isEnglish
          ? '🎮 Tap cards to flip them! Find matching pairs! 🎮'
          : '🎮 ¡Toca las tarjetas para voltearlas! ¡Encuentra las parejas! 🎮',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  
  

  Widget _buildHeader(AppLocalizations localizations) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const SizedBox(),
        Column(
          children: [
            Text(
              '${localizations.score}: $_score',
              style: GoogleFonts.fredoka(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              '${localizations.level}: $_level',
              style: GoogleFonts.comicNeue(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }

}

// Expandable Unit Card Widget
class _ExpandableUnitCard extends StatefulWidget {
  final MeasurementUnit unit;
  final AppLocalizations localizations;
  final VoidCallback onTap;

  const _ExpandableUnitCard({
    required this.unit,
    required this.localizations,
    required this.onTap,
  });

  @override
  State<_ExpandableUnitCard> createState() => _ExpandableUnitCardState();
}

class _ExpandableUnitCardState extends State<_ExpandableUnitCard> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
        return Container(
          margin: const EdgeInsets.only(bottom: 15),
              decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: _isExpanded
                ? [Color(0xFFC4B5FD), Color(0xFFA78BFA)]
                : [Color(0xFF8B5CF6), Color(0xFF6B46C1)],
            ),
            borderRadius: BorderRadius.circular(20),
                border: Border.all(
              color: _isExpanded ? const Color(0xFFFFD700) : Colors.white,
              width: _isExpanded ? 3 : 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 10,
                spreadRadius: 2,
              ),
            ],
          ),
      child: Column(
        children: [
          InkWell(
            onTap: () {
              setState(() {
                _isExpanded = !_isExpanded;
              });
              // Speak unit name when tapped
              widget.onTap();
            },
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Text(widget.unit.emoji, style: const TextStyle(fontSize: 40)),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.localizations.isEnglish ? widget.unit.nameEn : widget.unit.nameEs,
                style: GoogleFonts.fredoka(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
                        ),
                        Text(
                          '(${widget.unit.symbol})',
                          style: GoogleFonts.comicNeue(
                            color: Colors.white.withOpacity(0.9),
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.localizations.isEnglish ? widget.unit.descriptionEn : widget.unit.descriptionEs,
                          style: GoogleFonts.comicNeue(
                            color: Colors.white.withOpacity(0.9),
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _isExpanded ? Icons.expand_less : Icons.expand_more,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
          ),
          if (_isExpanded)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildConversionRates(),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildConversionRates() {
    final allUnits = MeasurementData.getAllUnits();
    final otherUnits = allUnits.where((u) => u.symbol != widget.unit.symbol).toList();
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.localizations.isEnglish ? 'Conversion Rates:' : 'Tasas de Conversión:',
          style: GoogleFonts.fredoka(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        ...otherUnits.map((otherUnit) {
          final converted = MeasurementData.convert(1.0, widget.unit.symbol, otherUnit.symbol);
          return Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Text(
                  '1 ${widget.unit.symbol} = ',
                  style: GoogleFonts.comicNeue(
                    color: Colors.white.withOpacity(0.95),
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${converted.toStringAsFixed(4)} ${otherUnit.symbol}',
                  style: GoogleFonts.comicNeue(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
          ),
        );
      }).toList(),
      ],
    );
  }
}

// Comparison Tool Widget
class _ComparisonToolWidget extends StatefulWidget {
  final AppLocalizations localizations;
  final Function(double, MeasurementUnit) onSpeakUnit;

  const _ComparisonToolWidget({
    required this.localizations,
    required this.onSpeakUnit,
  });

  @override
  State<_ComparisonToolWidget> createState() => _ComparisonToolWidgetState();
}

class _ComparisonToolWidgetState extends State<_ComparisonToolWidget> {
  final TextEditingController _valueController = TextEditingController(text: '1');
  String _selectedUnit = 'm';

  @override
  void dispose() {
    _valueController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final units = MeasurementData.getAllUnits();
    final value = double.tryParse(_valueController.text) ?? 1.0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF8B5CF6), Color(0xFF6B46C1)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
            widget.localizations.isEnglish ? 'Compare Measurements' : 'Comparar Medidas',
            style: GoogleFonts.fredoka(
              color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            widget.localizations.isEnglish 
              ? 'See how different units relate to each other!'
              : '¡Ve cómo se relacionan las diferentes unidades entre sí!',
          style: GoogleFonts.comicNeue(
              color: Colors.white.withOpacity(0.9),
              fontSize: 16,
              fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 20),
          Row(
            children: [
              Text(
                widget.localizations.isEnglish ? 'Show me:' : 'Muéstrame:',
                style: GoogleFonts.fredoka(
                  color: Colors.white,
                  fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
              ),
              const SizedBox(width: 15),
              SizedBox(
                width: 100,
                child: TextField(
                  controller: _valueController,
                  style: GoogleFonts.comicNeue(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.1),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Colors.white54),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Colors.white54),
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white54),
                  ),
                  child: DropdownButton<String>(
                    value: _selectedUnit,
                    isExpanded: true,
                    dropdownColor: const Color(0xFF2E5B8A),
                    style: const TextStyle(color: Colors.white),
                    underline: const SizedBox(),
                    items: units.map((unit) {
                      return DropdownMenuItem<String>(
                        value: unit.symbol,
                        child: Text(
                          '${widget.localizations.isEnglish ? unit.nameEn : unit.nameEs} (${unit.symbol})',
                        ),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          _selectedUnit = value;
                        });
                      }
                    },
                  ),
                ),
              ),
            ],
        ),
        const SizedBox(height: 20),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: units.where((u) => u.symbol != _selectedUnit).map((unit) {
              final converted = MeasurementData.convert(value, _selectedUnit, unit.symbol);
              return GestureDetector(
                onTap: () => widget.onSpeakUnit(converted, unit),
                child: Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white.withOpacity(0.2)),
                  ),
                  child: Column(
                    children: [
                      Text(
                        widget.localizations.isEnglish ? unit.nameEn : unit.nameEs,
                        style: GoogleFonts.fredoka(
                          color: Color(0xFFFFD700),
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '${converted.toStringAsFixed(2)} ${unit.symbol}',
                            style: GoogleFonts.comicNeue(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(width: 5),
                          const Icon(Icons.volume_up, color: Colors.white, size: 14),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

// Game data classes
class Treasure {
  final String emoji;
  final double value;
  final MeasurementUnit unit;
  final String id;
  final bool isCorrect;
  bool isCollected;
  
  Treasure({
    required this.emoji,
    required this.value,
    required this.unit,
    required this.id,
    required this.isCorrect,
    this.isCollected = false,
  });
}

class MeasurementObject {
  final int id;
  final String emoji;
  final String name;
  final double value;
  final MeasurementUnit unit;
  bool isMatched;
  
  MeasurementObject({
    required this.id,
    required this.emoji,
    required this.name,
    required this.value,
    required this.unit,
    this.isMatched = false,
  });
}

class MeasurementCard {
  final String id;
  final double value;
  final MeasurementUnit unit;
  final bool isCorrect;
  final int matchedObjectId;
  bool isMatched;
  
  MeasurementCard({
    required this.id,
    required this.value,
    required this.unit,
    required this.isCorrect,
    required this.matchedObjectId,
    this.isMatched = false,
  });
}

class Gate {
  final double requiredValue;
  final MeasurementUnit requiredUnit;
  final String id;
  
  Gate({
    required this.requiredValue,
    required this.requiredUnit,
    required this.id,
  });
}


// Custom painter for game background
class _GameBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Sun
    final sunPaint = Paint()
      ..color = Color(0xFFFFF8DC)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(size.width * 0.85, size.height * 0.15),
      size.width * 0.12,
      sunPaint,
    );
    
    // Sun rays
    final rayPaint = Paint()
      ..color = Color(0xFFFFF8DC).withOpacity(0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    for (int i = 0; i < 8; i++) {
      final angle = (i * math.pi / 4);
      final startX = size.width * 0.85 + math.cos(angle) * size.width * 0.12;
      final startY = size.height * 0.15 + math.sin(angle) * size.width * 0.12;
      final endX = size.width * 0.85 + math.cos(angle) * size.width * 0.18;
      final endY = size.height * 0.15 + math.sin(angle) * size.width * 0.18;
      canvas.drawLine(Offset(startX, startY), Offset(endX, endY), rayPaint);
    }
    
    // Clouds
    final cloudPaint = Paint()
      ..color = Colors.white.withOpacity(0.8)
      ..style = PaintingStyle.fill;
    
    // Cloud 1
    _drawCloud(canvas, Offset(size.width * 0.2, size.height * 0.2), size.width * 0.15, cloudPaint);
    // Cloud 2
    _drawCloud(canvas, Offset(size.width * 0.6, size.height * 0.25), size.width * 0.12, cloudPaint);
    // Cloud 3
    _drawCloud(canvas, Offset(size.width * 0.4, size.height * 0.15), size.width * 0.10, cloudPaint);
    
    // Decorative circles (bubbles/particles)
    final bubblePaint = Paint()
      ..color = Colors.white.withOpacity(0.3)
      ..style = PaintingStyle.fill;
    
    canvas.drawCircle(Offset(size.width * 0.1, size.height * 0.5), 20, bubblePaint);
    canvas.drawCircle(Offset(size.width * 0.9, size.height * 0.6), 15, bubblePaint);
    canvas.drawCircle(Offset(size.width * 0.05, size.height * 0.7), 25, bubblePaint);
    canvas.drawCircle(Offset(size.width * 0.95, size.height * 0.4), 18, bubblePaint);
  }
  
  void _drawCloud(Canvas canvas, Offset center, double size, Paint paint) {
    canvas.drawCircle(Offset(center.dx - size * 0.3, center.dy), size * 0.4, paint);
    canvas.drawCircle(Offset(center.dx, center.dy), size * 0.5, paint);
    canvas.drawCircle(Offset(center.dx + size * 0.3, center.dy), size * 0.4, paint);
    canvas.drawCircle(Offset(center.dx - size * 0.15, center.dy - size * 0.2), size * 0.35, paint);
    canvas.drawCircle(Offset(center.dx + size * 0.15, center.dy - size * 0.2), size * 0.35, paint);
  }
  
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

