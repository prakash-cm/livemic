import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LiveMicApp());
}

class LiveMicApp extends StatelessWidget {
  const LiveMicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'LiveMic',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF090D18),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF735CFF), brightness: Brightness.dark),
      ),
      home: const LiveMicHome(),
    );
  }
}

class LiveMicHome extends StatefulWidget {
  const LiveMicHome({super.key});

  @override
  State<LiveMicHome> createState() => _LiveMicHomeState();
}

class _LiveMicHomeState extends State<LiveMicHome> with SingleTickerProviderStateMixin {
  static const platform = MethodChannel('com.vobottechnology.livemic/audio');

  bool isRunning = false;
  bool isLoading = false;
  String status = 'Ready to start';
  String outputDevice = 'Phone Speaker';
  late AnimationController animationController;

  @override
  void initState() {
    super.initState();

    animationController = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  }

  @override
  void dispose() {
    animationController.dispose();
    super.dispose();
  }

  Future<void> toggleAudio() async {
    if (isLoading) return;

    setState(() {
      isLoading = true;
      status = isRunning ? 'Stopping audio...' : 'Starting audio...';
    });

    try {
      if (isRunning) {
        await platform.invokeMethod('stop');

        if (!mounted) return;

        setState(() {
          isRunning = false;
          status = 'Ready to start';
        });
      } else {
        final result = await platform.invokeMethod<bool>('start');

        if (!mounted) return;

        setState(() {
          isRunning = result == true;
          status = isRunning ? 'Microphone is live' : 'Unable to start audio';
        });
      }
    } on PlatformException catch (e) {
      if (!mounted) return;

      setState(() {
        isRunning = false;
        status = e.message ?? 'Audio engine error';
      });

      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(status), backgroundColor: Colors.redAccent));
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isRunning = false;
        status = 'Audio engine unavailable';
      });
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Widget buildWaveform() {
    return AnimatedBuilder(
      animation: animationController,
      builder: (context, child) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(35, (index) {
            final height = isRunning ? 8 + (index % 7 + 1) * (8 + animationController.value * 20) : 5.0;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 2),
              width: 4,
              height: height,
              decoration: BoxDecoration(color: isRunning ? const Color(0xFF8B78FF) : const Color(0xFF34394B), borderRadius: BorderRadius.circular(10)),
            );
          }),
        );
      },
    );
  }

  Widget buildDeviceCard({required IconData icon, required String title, required String subtitle, required bool active}) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF141A2A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF252D42)),
      ),
      child: Row(
        children: [
          Container(
            height: 46,
            width: 46,
            decoration: BoxDecoration(color: const Color(0xFF24213F), borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: const Color(0xFF9B8AFF)),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 5),
                Text(subtitle, style: const TextStyle(color: Color(0xFF8992A8), fontSize: 12)),
              ],
            ),
          ),
          Icon(active ? Icons.check_circle : Icons.circle_outlined, color: active ? const Color(0xFF39DCA5) : const Color(0xFF657087), size: 20),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    height: 46,
                    width: 46,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF806BFF), Color(0xFF4935C7)]),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Icon(Icons.graphic_eq_rounded, color: Colors.white, size: 27),
                  ),
                  const SizedBox(width: 12),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('LiveMic', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold, letterSpacing: 0.4)),
                      Text('REAL-TIME AUDIO', style: TextStyle(color: Color(0xFF8992A8), fontSize: 10, letterSpacing: 2)),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                    decoration: BoxDecoration(color: const Color(0xFF151D2B), borderRadius: BorderRadius.circular(30)),
                    child: Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(color: isRunning ? const Color(0xFF39DCA5) : Colors.orangeAccent, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 7),
                        Text(isRunning ? 'LIVE' : 'IDLE', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Your voice.',
                style: TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.bold),
              ),
              const Text(
                'Amplified instantly.',
                style: TextStyle(color: Color(0xFF9585FF), fontSize: 25, fontWeight: FontWeight.bold),
              ),
              const Text('Turn your phone into a real-time microphone.', style: TextStyle(color: Color(0xFF8992A8), fontSize: 13)),
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1C2040), Color(0xFF11182A)]),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: const Color(0xFF39345F)),
                ),
                child: Column(
                  children: [
                    Text(
                      isRunning ? 'MICROPHONE ACTIVE' : 'MICROPHONE STANDBY',
                      style: const TextStyle(color: Color(0xFFAAA1FF), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 2),
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: isLoading ? null : toggleAudio,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        height: 142,
                        width: 142,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isRunning ? const Color(0xFF4938B8) : const Color(0xFF29254C),
                          border: Border.all(color: const Color(0xFF8270FF), width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF735CFF).withValues(alpha: isRunning ? 0.35 : 0.12),
                              blurRadius: isRunning ? 35 : 15,
                              spreadRadius: isRunning ? 7 : 2,
                            ),
                          ],
                        ),
                        child: Center(
                          child: isLoading
                              ? const CircularProgressIndicator(color: Colors.white)
                              : Icon(isRunning ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white, size: 58),
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    Text(
                      isRunning ? 'STOP MICROPHONE' : 'START MICROPHONE',
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                    ),

                    const SizedBox(height: 9),

                    Text(
                      status,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFF9CA6BC), fontSize: 12),
                    ),
                    const SizedBox(height: 28),
                    buildWaveform(),
                    const SizedBox(height: 12),
                    Text(isRunning ? 'Audio passthrough enabled' : 'Press the button to begin', style: const TextStyle(color: Color(0xFF8992A8), fontSize: 11)),
                    const SizedBox(height: 12),
                    const Row(
                      children: [
                        Icon(Icons.headphones_rounded, color: Color(0xFF9B8AFF), size: 25),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Use headphones for a better experience and to avoid audio feedback.',
                            style: TextStyle(color: Color(0xFF8992A8), fontSize: 12, height: 1.45),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Devices section
              const Text(
                'AUDIO ROUTING',
                style: TextStyle(color: Color(0xFF8992A8), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 2),
              ),

              const SizedBox(height: 10),

              buildDeviceCard(icon: Icons.mic_none_rounded, title: 'Microphone', subtitle: 'Built-in phone microphone', active: isRunning),

              const SizedBox(height: 10),

              buildDeviceCard(icon: Icons.volume_up_rounded, title: 'Output device', subtitle: outputDevice, active: true),

              const SizedBox(height: 10),

              // Info card
              Container(
                padding: const EdgeInsets.all(17),
                decoration: BoxDecoration(
                  color: const Color(0xFF121827),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFF252D42)),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.shield_outlined, color: Color(0xFF39DCA5), size: 23),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Private & Offline',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                          SizedBox(height: 5),
                          Text('Audio is processed locally. No cloud streaming or audio recording.', style: TextStyle(color: Color(0xFF8992A8), fontSize: 12, height: 1.5)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 25),
              const Center(
                child: Text('LIVEMIC  •  VERSION 1.0', style: TextStyle(color: Color(0xFF566078), fontSize: 10, letterSpacing: 2)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
