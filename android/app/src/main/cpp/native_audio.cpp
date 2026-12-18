
#include <jni.h>
#include <oboe/Oboe.h>
#include <atomic>
#include <array>
#include <cstdint>
#include <memory>
#include <string>

class AudioRingBuffer {
private:
    static constexpr uint32_t SIZE = 65536;
    static constexpr uint32_t MASK = SIZE - 1;

    std::array<float, SIZE> data{};
    std::atomic<uint32_t> writeIndex{0};
    std::atomic<uint32_t> readIndex{0};

public:
    void reset() {
        writeIndex.store(0, std::memory_order_relaxed);
        readIndex.store(0, std::memory_order_relaxed);
    }

    void write(const float* input, int32_t count) {
        uint32_t write = writeIndex.load(std::memory_order_relaxed);
        uint32_t read = readIndex.load(std::memory_order_acquire);

        for (int32_t i = 0; i < count; ++i) {
            uint32_t next = (write + 1) & MASK;

            if (next == read) {
                break; // Buffer full: drop newest samples.
            }

            data[write] = input[i];
            write = next;
        }

        writeIndex.store(write, std::memory_order_release);
    }

    float read() {
        uint32_t read = readIndex.load(std::memory_order_relaxed);
        uint32_t write = writeIndex.load(std::memory_order_acquire);

        if (read == write) {
            return 0.0f;
        }

        float sample = data[read];
        readIndex.store((read + 1) & MASK, std::memory_order_release);
        return sample;
    }
};

class InputCallback : public oboe::AudioStreamDataCallback {
public:
    explicit InputCallback(AudioRingBuffer& buffer) : buffer(buffer) {}

    oboe::DataCallbackResult onAudioReady(
        oboe::AudioStream* stream,
        void* audioData,
        int32_t numFrames
    ) override {
        if (!audioData || stream->getFormat() != oboe::AudioFormat::Float) {
            return oboe::DataCallbackResult::Stop;
        }

        const auto* input = static_cast<const float*>(audioData);
        int channels = stream->getChannelCount();

        if (channels <= 0) {
            return oboe::DataCallbackResult::Stop;
        }

        for (int32_t i = 0; i < numFrames; ++i) {
            buffer.write(&input[i * channels], 1);
        }

        return oboe::DataCallbackResult::Continue;
    }

private:
    AudioRingBuffer& buffer;
};

class OutputCallback : public oboe::AudioStreamDataCallback {
public:
    explicit OutputCallback(AudioRingBuffer& buffer) : buffer(buffer) {}

    oboe::DataCallbackResult onAudioReady(
        oboe::AudioStream* stream,
        void* audioData,
        int32_t numFrames
    ) override {
        if (!audioData || stream->getFormat() != oboe::AudioFormat::Float) {
            return oboe::DataCallbackResult::Stop;
        }

        auto* output = static_cast<float*>(audioData);
        int channels = stream->getChannelCount();

        if (channels <= 0) {
            return oboe::DataCallbackResult::Stop;
        }

        for (int32_t i = 0; i < numFrames; ++i) {
            float sample = buffer.read();

            for (int ch = 0; ch < channels; ++ch) {
                output[i * channels + ch] = sample;
            }
        }

        return oboe::DataCallbackResult::Continue;
    }

private:
    AudioRingBuffer& buffer;
};

class LiveMicEngine {
private:
    AudioRingBuffer buffer;

    InputCallback inputCallback{buffer};
    OutputCallback outputCallback{buffer};

    std::shared_ptr<oboe::AudioStream> inputStream;
    std::shared_ptr<oboe::AudioStream> outputStream;

    std::atomic<bool> running{false};
    std::string status = "Stopped";

public:
    bool start() {
        if (running.load()) return true;

        stop();
        buffer.reset();

        oboe::AudioStreamBuilder outputBuilder;

        outputBuilder.setDirection(oboe::Direction::Output);
        outputBuilder.setPerformanceMode(oboe::PerformanceMode::LowLatency);
        outputBuilder.setSharingMode(oboe::SharingMode::Shared);
        outputBuilder.setFormat(oboe::AudioFormat::Float);
        outputBuilder.setChannelCount(oboe::ChannelCount::Stereo);
        outputBuilder.setSampleRate(48000);
        outputBuilder.setDataCallback(&outputCallback);

        oboe::Result result = outputBuilder.openStream(outputStream);

        if (result != oboe::Result::OK || !outputStream) {
            status = "Output stream failed";
            outputStream.reset();
            return false;
        }

        oboe::AudioStreamBuilder inputBuilder;

        inputBuilder.setDirection(oboe::Direction::Input);
        inputBuilder.setPerformanceMode(oboe::PerformanceMode::LowLatency);
        inputBuilder.setSharingMode(oboe::SharingMode::Shared);
        inputBuilder.setFormat(oboe::AudioFormat::Float);
        inputBuilder.setChannelCount(oboe::ChannelCount::Mono);
        inputBuilder.setSampleRate(48000);
        inputBuilder.setInputPreset(oboe::InputPreset::Unprocessed);
        inputBuilder.setDataCallback(&inputCallback);

        result = inputBuilder.openStream(inputStream);

        if (result != oboe::Result::OK || !inputStream) {
            status = "Microphone stream failed";
            closeStreams();
            return false;
        }

        if (inputStream->getSampleRate() != outputStream->getSampleRate()) {
            status = "Input/output sample rate mismatch";
            closeStreams();
            return false;
        }

        if (inputStream->requestStart() != oboe::Result::OK) {
            status = "Microphone start failed";
            closeStreams();
            return false;
        }

        if (outputStream->requestStart() != oboe::Result::OK) {
            status = "Speaker start failed";
            closeStreams();
            return false;
        }

        running.store(true);
        status = "Running at 48000 Hz";
        return true;
    }

    void closeStreams() {
        running.store(false);

        if (inputStream) {
            inputStream->requestStop();
            inputStream->close();
            inputStream.reset();
        }

        if (outputStream) {
            outputStream->requestStop();
            outputStream->close();
            outputStream.reset();
        }
    }

    void stop() {
        closeStreams();
        status = "Stopped";
    }

    const char* getStatus() {
        return status.c_str();
    }

    ~LiveMicEngine() {
        stop();
    }
};

static LiveMicEngine engine;

extern "C"
JNIEXPORT jboolean JNICALL
Java_com_vobottechnology_livemic_MainActivity_nativeStart(
    JNIEnv*, jobject
) {
    return engine.start() ? JNI_TRUE : JNI_FALSE;
}

extern "C"
JNIEXPORT void JNICALL
Java_com_vobottechnology_livemic_MainActivity_nativeStop(
    JNIEnv*, jobject
) {
    engine.stop();
}

extern "C"
JNIEXPORT jstring JNICALL
Java_com_vobottechnology_livemic_MainActivity_nativeEngineStatus(
    JNIEnv* env, jobject
) {
    return env->NewStringUTF(engine.getStatus());
}
