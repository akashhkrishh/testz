import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:swtch_app_curosr/models/question_model.dart';
import 'package:swtch_app_curosr/screens/settings_screen.dart';
import 'package:swtch_app_curosr/screens/results_screen.dart';
import 'package:swtch_app_curosr/widgets/media_widget.dart';
import 'package:swtch_app_curosr/services/background_music_service.dart';
import 'package:swtch_app_curosr/services/sound_service.dart';
import 'package:provider/provider.dart';
import 'package:swtch_app_curosr/providers/settings_provider.dart';

class QuestionScreen extends StatefulWidget {
  final List<Question> questions;
  final bool isQuizMode;

  const QuestionScreen({
    super.key,
    required this.questions,
    this.isQuizMode = false,
  });

  @override
  State<QuestionScreen> createState() => _QuestionScreenState();
}

class _QuestionScreenState extends State<QuestionScreen> {
  int _currentIndex = 0;
  late Question _currentQuestion;
  Timer? _timer;
  int _timerSeconds = 45;
  bool _showHint = false;
  int? _selectedChoiceIndex;
  bool? _isCorrect;
  int _score = 0;
  int? _pausedTimeRemaining;
  final GlobalKey<MediaWidgetState> _mediaKey = GlobalKey<MediaWidgetState>();
  final BackgroundMusicService _musicService = BackgroundMusicService();
  final SoundService _soundService = SoundService();
  bool _hasAnswered = false;
  late final SettingsProvider _settingsProvider;

  @override
  void initState() {
    super.initState();
    _settingsProvider = Provider.of<SettingsProvider>(context, listen: false);
    _currentQuestion = widget.questions[_currentIndex];
    if (widget.isQuizMode) {
      startTimer();
    }
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    // Stop background music when entering question screen
    _musicService.stopBackgroundMusic();
  }

  @override
  void dispose() {
    _timer?.cancel();
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    // Resume background music when leaving question screen if it was enabled
    if (_settingsProvider.isMusicEnabled) {
      _musicService.playBackgroundMusic();
    }
    _soundService.dispose();
    super.dispose();
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent && _selectedChoiceIndex == null) {
      if (event.logicalKey == LogicalKeyboardKey.digit1) {
        _handleAnswer(0);
        return true;
      } else if (event.logicalKey == LogicalKeyboardKey.digit2) {
        _handleAnswer(1);
        return true;
      }
    }
    return false;
  }

  void startTimer([int? initialTime]) {
    _timerSeconds = initialTime ?? 45;
    _showHint = _timerSeconds <= 20;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        _timerSeconds--;
        if (_timerSeconds <= 20) {
          _showHint = true;
        }
        if (_timerSeconds <= 0) {
          timer.cancel();
          _handleAnswer(null); // Timeout
        }
      });
    });
  }

  void _resetAndGoToNext() {
    _timer?.cancel();
    _pausedTimeRemaining = null;
    _hasAnswered = false;
    if (_currentIndex < widget.questions.length - 1) {
      setState(() {
        _currentIndex++;
        _currentQuestion = widget.questions[_currentIndex];
        _selectedChoiceIndex = null;
        _isCorrect = null;
        if (widget.isQuizMode) {
          startTimer();
        }
      });
    } else {
      if (widget.isQuizMode) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => ResultsScreen(
              score: _score,
              totalQuestions: widget.questions.length,
            ),
          ),
        );
      } else {
        Navigator.pop(context);
      }
    }
  }

  void _handleAnswer(int? choiceIndex) {
    if (_hasAnswered) return;
    _hasAnswered = true;
    _timer?.cancel();
    // Stop any playing media when answer is selected
    _mediaKey.currentState?.stopPlayback();
    
    final isCorrect = (choiceIndex == 0 && _currentQuestion.answer == 'A') ||
                      (choiceIndex == 1 && _currentQuestion.answer == 'B');

    if (isCorrect && widget.isQuizMode) {
      _score++;
    }

    setState(() {
      _selectedChoiceIndex = choiceIndex;
      _isCorrect = isCorrect;
    });

    // Play sound effect if enabled
    if (mounted) {
      final settingsProvider = Provider.of<SettingsProvider>(context, listen: false);
      if (settingsProvider.isSfxEnabled) {
        if (isCorrect) {
          _soundService.playCorrectSound();
        } else {
          _soundService.playIncorrectSound();
        }
      }
    }

    // Also provide accessible feedback
    final String feedback;
    if (choiceIndex == null) {
      feedback = 'Time\'s up';
    } else {
      feedback = isCorrect ? 'Correct' : 'Incorrect';
    }
    SemanticsService.announce(feedback, TextDirection.ltr);

    Future.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;
      _resetAndGoToNext();
    });
  }

  void _pauseGame() {
    _timer?.cancel();
    _pausedTimeRemaining = _timerSeconds;
    _mediaKey.currentState?.stopPlayback();
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.pause_circle_filled, color: Colors.blue),
              SizedBox(width: 8),
              Text('Game Paused'),
            ],
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                button: true,
                label: 'Resume Quiz',
                hint: 'Continue playing from where you left off',
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                    if (widget.isQuizMode) {
                      startTimer(_pausedTimeRemaining);
                    }
                    _pausedTimeRemaining = null;
                  },
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Resume'),
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Semantics(
                button: true,
                label: 'Return to Home Screen',
                hint: 'Exit quiz and go back to main menu',
                child: ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(dialogContext); // Close the pause menu first
                    final shouldExit = await _showExitConfirmationDialog();
                    if (shouldExit) {
                      if (mounted) {
                        if (_settingsProvider.isMusicEnabled) {
                          await _musicService.playBackgroundMusic();
                        }
                        Navigator.popUntil(context, (route) => route.isFirst);
                      }
                    }
                  },
                  icon: const Icon(Icons.home),
                  label: const Text('Return to Home'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.grey,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Semantics(
                button: true,
                label: 'Open Settings',
                hint: 'Adjust app settings and preferences',
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const SettingsScreen()),
                    );
                  },
                  icon: const Icon(Icons.settings),
                  label: const Text('Settings'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.grey.shade700,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<bool> _showExitConfirmationDialog() async {
    _timer?.cancel();
    _mediaKey.currentState?.stopPlayback();
    final shouldExit = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Exit Quiz?'),
        content: const Text('Your progress will be lost.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context, false);
            },
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context, true);
            },
            child: const Text('Exit'),
          ),
        ],
      ),
    );

    if (shouldExit == null || !shouldExit) {
      if (widget.isQuizMode) {
        startTimer(_timerSeconds); // Resume timer
      }
      return false;
    }

    return true;
  }

  Color _getButtonColor(int choiceIndex) {
    if (_selectedChoiceIndex == null) {
      if (choiceIndex == 0) {
        return const Color(0xFF81cdf1); // Custom color for left button
      } else {
        return const Color(0xFFc84ccb); // Custom color for right button
      }
    }
    if (_selectedChoiceIndex != choiceIndex) {
      return Colors.grey;
    }
    return _isCorrect! ? Colors.green : Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        final shouldPop = await _showExitConfirmationDialog();
        if (shouldPop) {
          // Resume background music before popping if enabled
          if (_settingsProvider.isMusicEnabled) {
            await _musicService.playBackgroundMusic();
          }
        }
        return shouldPop;
      },
      child: Scaffold(
        appBar: AppBar(
          title: Semantics(
            header: true,
            label: 'Question ${_currentIndex + 1} of ${widget.questions.length}',
            child: Text('Question ${_currentIndex + 1}/${widget.questions.length}'),
          ),
          centerTitle: true,
          elevation: 0,
          actions: [
            IconButton(
              icon: const Icon(Icons.pause),
              tooltip: 'Pause Quiz',
              onPressed: _pauseGame,
            ),
            if (widget.isQuizMode)
              Semantics(
                label: _timerSeconds <= 10 
                    ? 'Warning: $_timerSeconds seconds remaining' 
                    : '$_timerSeconds seconds remaining',
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: _timerSeconds <= 10
                        ? Colors.red.withOpacity(0.2)
                        : Theme.of(context).primaryColor.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.timer,
                        size: 20,
                        color: _timerSeconds <= 10 ? Colors.red : null,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$_timerSeconds',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: _timerSeconds <= 10 ? Colors.red : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        body: OrientationBuilder(
          builder: (context, orientation) {
            if (orientation == Orientation.portrait) {
              return _buildPortraitLayout();
            } else {
              return _buildLandscapeLayout();
            }
          },
        ),
      ),
    );
  }

  Widget _buildPortraitLayout() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Theme.of(context).scaffoldBackgroundColor,
            Theme.of(context).primaryColor.withOpacity(0.1),
          ],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildQuestionCard(),
                const SizedBox(height: 20),
                _buildMediaWidget(),
                if (_selectedChoiceIndex != null && _isCorrect != null)
                  _buildFeedbackIndicator(),
                const SizedBox(height: 140),
                if (widget.isQuizMode ? _showHint : true) _buildHintButton(),
                _buildAnswerButtonsRow(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLandscapeLayout() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Theme.of(context).scaffoldBackgroundColor,
            Theme.of(context).primaryColor.withOpacity(0.1),
          ],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 3,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildQuestionCard(),
                      const SizedBox(height: 20),
                      _buildMediaWidget(),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                flex: 2,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_selectedChoiceIndex != null && _isCorrect != null)
                        _buildFeedbackIndicator(),
                      const SizedBox(height: 16),
                      _buildAnswerButtonsColumn(),
                      const SizedBox(height: 16),
                      if (widget.isQuizMode ? _showHint : true)
                        _buildHintButton(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuestionCard() {
    return Semantics(
      header: true,
      label: 'Question: ${_currentQuestion.question}',
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            _currentQuestion.question,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _buildMediaWidget() {
    return MediaWidget(
      key: _mediaKey,
      question: _currentQuestion,
    );
  }

  Widget _buildFeedbackIndicator() {
    return Semantics(
      label: _isCorrect! ? 'Answer is correct!' : 'Answer is incorrect!',
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 20),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
        decoration: BoxDecoration(
          color: _isCorrect! ? Colors.green.withOpacity(0.2) : Colors.red.withOpacity(0.2),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _isCorrect! ? Icons.check_circle : Icons.cancel,
              color: _isCorrect! ? Colors.green : Colors.red,
              size: 28,
            ),
            const SizedBox(width: 8),
            Text(
              _isCorrect! ? 'Correct!' : 'Incorrect!',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: _isCorrect! ? Colors.green : Colors.red,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHintButton() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Semantics(
        button: true,
        enabled: _selectedChoiceIndex == null,
        label: 'Show Hint',
        hint: 'Double tap to see a hint for this question',
        child: ElevatedButton.icon(
          onPressed: _selectedChoiceIndex != null
              ? null
              : () {
                  showDialog(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Row(
                        children: [
                          Icon(Icons.lightbulb, color: Colors.amber),
                          SizedBox(width: 8),
                          Text('Hint'),
                        ],
                      ),
                      content: Text(_currentQuestion.hint),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      actions: [
                        Semantics(
                          button: true,
                          label: 'Close hint dialog',
                          child: TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Got it'),
                          ),
                        ),
                      ],
                    ),
                  );
                },
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.amber.withOpacity(0.2),
            foregroundColor: Colors.amber.shade800,
          ),
          icon: const Icon(Icons.lightbulb_outline),
          label: const Text('Show Hint'),
        ),
      ),
    );
  }

  Widget _buildAnswerButtonsRow() {
    return Row(
      children: [
        Expanded(
          child: _buildAnswerButton(0),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildAnswerButton(1),
        ),
      ],
    );
  }

  Widget _buildAnswerButtonsColumn() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildAnswerButton(0),
        const SizedBox(height: 16),
        _buildAnswerButton(1),
      ],
    );
  }

  Widget _buildAnswerButton(int choiceIndex) {
    final choiceText = choiceIndex == 0 ? _currentQuestion.choice1 : _currentQuestion.choice2;
    return Semantics(
      button: true,
      label: 'Answer choice ${choiceIndex + 1}: $choiceText',
      hint: 'Selects $choiceText as the answer',
      excludeSemantics: true,
      child: ElevatedButton(
        onPressed: _selectedChoiceIndex != null ? null : () => _handleAnswer(choiceIndex),
        style: ElevatedButton.styleFrom(
          backgroundColor: _getButtonColor(choiceIndex),
          padding: const EdgeInsets.symmetric(vertical: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
          elevation: 4,
        ),
        child: Text(
          choiceText,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
