#include "napi/native_api.h"

#include <array>
#include <cstdint>
#include <memory>
#include <queue>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
constexpr std::array<uint8_t, 4> MAGIC = {'Q', 'H', 'C', '1'};

struct HuffmanNode {
    uint32_t frequency;
    uint16_t minSymbol;
    int symbol;
    std::unique_ptr<HuffmanNode> left;
    std::unique_ptr<HuffmanNode> right;

    HuffmanNode(uint32_t nextFrequency, int nextSymbol)
        : frequency(nextFrequency), minSymbol(static_cast<uint16_t>(nextSymbol)), symbol(nextSymbol) {}

    HuffmanNode(std::unique_ptr<HuffmanNode> nextLeft, std::unique_ptr<HuffmanNode> nextRight)
        : frequency(nextLeft->frequency + nextRight->frequency),
          minSymbol(nextLeft->minSymbol < nextRight->minSymbol ? nextLeft->minSymbol : nextRight->minSymbol),
          symbol(-1),
          left(std::move(nextLeft)),
          right(std::move(nextRight)) {}

    bool IsLeaf() const
    {
        return left == nullptr && right == nullptr;
    }
};

struct HeapNode {
    uint32_t frequency;
    uint16_t minSymbol;
    size_t serial;
    std::unique_ptr<HuffmanNode> node;
};

struct HeapCompare {
    bool operator()(const HeapNode& left, const HeapNode& right) const
    {
        if (left.frequency != right.frequency) {
            return left.frequency > right.frequency;
        }
        if (left.minSymbol != right.minSymbol) {
            return left.minSymbol > right.minSymbol;
        }
        return left.serial > right.serial;
    }
};

void PushUint16(std::vector<uint8_t>& bytes, uint16_t value)
{
    bytes.push_back(static_cast<uint8_t>(value & 0xFF));
    bytes.push_back(static_cast<uint8_t>((value >> 8) & 0xFF));
}

void PushUint32(std::vector<uint8_t>& bytes, uint32_t value)
{
    bytes.push_back(static_cast<uint8_t>(value & 0xFF));
    bytes.push_back(static_cast<uint8_t>((value >> 8) & 0xFF));
    bytes.push_back(static_cast<uint8_t>((value >> 16) & 0xFF));
    bytes.push_back(static_cast<uint8_t>((value >> 24) & 0xFF));
}

uint16_t ReadUint16(const std::vector<uint8_t>& bytes, size_t& offset)
{
    if (offset + 2 > bytes.size()) {
        throw std::runtime_error("compressed payload header is incomplete");
    }
    uint16_t value = static_cast<uint16_t>(bytes[offset]) |
        (static_cast<uint16_t>(bytes[offset + 1]) << 8);
    offset += 2;
    return value;
}

uint32_t ReadUint32(const std::vector<uint8_t>& bytes, size_t& offset)
{
    if (offset + 4 > bytes.size()) {
        throw std::runtime_error("compressed payload header is incomplete");
    }
    uint32_t value = static_cast<uint32_t>(bytes[offset]) |
        (static_cast<uint32_t>(bytes[offset + 1]) << 8) |
        (static_cast<uint32_t>(bytes[offset + 2]) << 16) |
        (static_cast<uint32_t>(bytes[offset + 3]) << 24);
    offset += 4;
    return value;
}

std::unique_ptr<HuffmanNode> BuildTree(const std::array<uint32_t, 256>& frequencies)
{
    std::priority_queue<HeapNode, std::vector<HeapNode>, HeapCompare> heap;
    size_t serial = 0;

    for (size_t index = 0; index < frequencies.size(); index += 1) {
        if (frequencies[index] == 0) {
            continue;
        }

        HeapNode item {
            frequencies[index],
            static_cast<uint16_t>(index),
            serial++,
            std::make_unique<HuffmanNode>(frequencies[index], static_cast<int>(index))
        };
        heap.push(std::move(item));
    }

    if (heap.empty()) {
        return nullptr;
    }

    while (heap.size() > 1) {
        HeapNode left = std::move(const_cast<HeapNode&>(heap.top()));
        heap.pop();
        HeapNode right = std::move(const_cast<HeapNode&>(heap.top()));
        heap.pop();

        auto parent = std::make_unique<HuffmanNode>(std::move(left.node), std::move(right.node));
        HeapNode next {
            parent->frequency,
            parent->minSymbol,
            serial++,
            std::move(parent)
        };
        heap.push(std::move(next));
    }

    HeapNode root = std::move(const_cast<HeapNode&>(heap.top()));
    return std::move(root.node);
}

void BuildCodeTable(const HuffmanNode* node, const std::string& prefix, std::array<std::string, 256>& codeTable)
{
    if (node == nullptr) {
        return;
    }

    if (node->IsLeaf()) {
        codeTable[static_cast<size_t>(node->symbol)] = prefix.length() > 0 ? prefix : "0";
        return;
    }

    BuildCodeTable(node->left.get(), prefix + "0", codeTable);
    BuildCodeTable(node->right.get(), prefix + "1", codeTable);
}

std::string Base64Encode(const std::vector<uint8_t>& input)
{
    static const char* table = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    std::string output;
    output.reserve(((input.size() + 2) / 3) * 4);

    for (size_t index = 0; index < input.size(); index += 3) {
        const uint32_t chunk0 = input[index];
        const uint32_t chunk1 = index + 1 < input.size() ? input[index + 1] : 0;
        const uint32_t chunk2 = index + 2 < input.size() ? input[index + 2] : 0;
        const uint32_t merged = (chunk0 << 16) | (chunk1 << 8) | chunk2;

        output.push_back(table[(merged >> 18) & 0x3F]);
        output.push_back(table[(merged >> 12) & 0x3F]);
        output.push_back(index + 1 < input.size() ? table[(merged >> 6) & 0x3F] : '=');
        output.push_back(index + 2 < input.size() ? table[merged & 0x3F] : '=');
    }

    return output;
}

std::vector<uint8_t> Base64Decode(const std::string& input)
{
    std::array<int, 256> reverseTable {};
    reverseTable.fill(-1);
    const std::string alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    for (size_t index = 0; index < alphabet.size(); index += 1) {
        reverseTable[static_cast<size_t>(alphabet[index])] = static_cast<int>(index);
    }

    std::vector<uint8_t> output;
    output.reserve((input.size() / 4) * 3);

    uint32_t buffer = 0;
    int bitsCollected = 0;
    for (char current : input) {
        if (current == '=') {
            break;
        }
        if (current == '\n' || current == '\r' || current == ' ' || current == '\t') {
            continue;
        }

        const int decoded = reverseTable[static_cast<uint8_t>(current)];
        if (decoded < 0) {
            throw std::runtime_error("compressed payload contains invalid base64 characters");
        }

        buffer = (buffer << 6) | static_cast<uint32_t>(decoded);
        bitsCollected += 6;
        if (bitsCollected >= 8) {
            bitsCollected -= 8;
            output.push_back(static_cast<uint8_t>((buffer >> bitsCollected) & 0xFF));
        }
    }

    return output;
}

std::vector<uint8_t> CompressBytes(const std::string& text)
{
    std::array<uint32_t, 256> frequencies {};
    frequencies.fill(0);
    for (unsigned char current : text) {
        frequencies[current] += 1;
    }

    std::vector<uint8_t> result;
    result.insert(result.end(), MAGIC.begin(), MAGIC.end());
    PushUint32(result, static_cast<uint32_t>(text.size()));

    uint16_t uniqueCount = 0;
    for (uint32_t frequency : frequencies) {
        if (frequency > 0) {
            uniqueCount += 1;
        }
    }
    PushUint16(result, uniqueCount);

    for (size_t index = 0; index < frequencies.size(); index += 1) {
        if (frequencies[index] == 0) {
            continue;
        }
        result.push_back(static_cast<uint8_t>(index));
        PushUint32(result, frequencies[index]);
    }

    if (text.empty() || uniqueCount <= 1) {
        return result;
    }

    auto root = BuildTree(frequencies);
    std::array<std::string, 256> codeTable {};
    BuildCodeTable(root.get(), "", codeTable);

    uint8_t currentByte = 0;
    int bitCount = 0;
    for (unsigned char current : text) {
        const std::string& code = codeTable[current];
        for (char bit : code) {
            currentByte = static_cast<uint8_t>((currentByte << 1) | (bit == '1' ? 1 : 0));
            bitCount += 1;
            if (bitCount == 8) {
                result.push_back(currentByte);
                currentByte = 0;
                bitCount = 0;
            }
        }
    }

    if (bitCount > 0) {
        currentByte = static_cast<uint8_t>(currentByte << (8 - bitCount));
        result.push_back(currentByte);
    }

    return result;
}

std::string DecompressBytes(const std::vector<uint8_t>& bytes)
{
    if (bytes.size() < MAGIC.size() + 6) {
        throw std::runtime_error("compressed payload is too short");
    }

    for (size_t index = 0; index < MAGIC.size(); index += 1) {
        if (bytes[index] != MAGIC[index]) {
            throw std::runtime_error("compressed payload magic header is invalid");
        }
    }

    size_t offset = MAGIC.size();
    const uint32_t originalLength = ReadUint32(bytes, offset);
    const uint16_t uniqueCount = ReadUint16(bytes, offset);

    std::array<uint32_t, 256> frequencies {};
    frequencies.fill(0);

    for (uint16_t index = 0; index < uniqueCount; index += 1) {
        if (offset >= bytes.size()) {
            throw std::runtime_error("compressed payload symbol table is incomplete");
        }
        const uint8_t symbol = bytes[offset++];
        frequencies[symbol] = ReadUint32(bytes, offset);
    }

    if (originalLength == 0 || uniqueCount == 0) {
        return "";
    }

    auto root = BuildTree(frequencies);
    if (root == nullptr) {
        throw std::runtime_error("failed to rebuild Huffman tree");
    }

    std::string output;
    output.reserve(originalLength);

    if (root->IsLeaf()) {
        output.assign(originalLength, static_cast<char>(root->symbol));
        return output;
    }

    const HuffmanNode* currentNode = root.get();
    for (; offset < bytes.size() && output.size() < originalLength; offset += 1) {
        uint8_t currentByte = bytes[offset];
        for (int bitIndex = 7; bitIndex >= 0 && output.size() < originalLength; bitIndex -= 1) {
            const bool bit = ((currentByte >> bitIndex) & 0x01) == 1;
            currentNode = bit ? currentNode->right.get() : currentNode->left.get();
            if (currentNode == nullptr) {
                throw std::runtime_error("compressed payload body is invalid");
            }
            if (currentNode->IsLeaf()) {
                output.push_back(static_cast<char>(currentNode->symbol));
                currentNode = root.get();
            }
        }
    }

    if (output.size() != originalLength) {
        throw std::runtime_error("compressed payload body is incomplete");
    }

    return output;
}

std::string GetStringArgument(napi_env env, napi_value value)
{
    size_t length = 0;
    napi_get_value_string_utf8(env, value, nullptr, 0, &length);
    std::string result(length, '\0');
    napi_get_value_string_utf8(env, value, result.empty() ? nullptr : &result[0], length + 1, &length);
    return result;
}

napi_value CreateString(napi_env env, const std::string& value)
{
    napi_value output = nullptr;
    napi_create_string_utf8(env, value.c_str(), value.length(), &output);
    return output;
}

napi_value CreateUint32(napi_env env, uint32_t value)
{
    napi_value output = nullptr;
    napi_create_uint32(env, value, &output);
    return output;
}

void ThrowError(napi_env env, const std::string& message)
{
    napi_throw_error(env, nullptr, message.c_str());
}

napi_value CompressText(napi_env env, napi_callback_info info)
{
    size_t argc = 1;
    napi_value args[1] = {nullptr};
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);
    if (argc != 1) {
        ThrowError(env, "compressText expects exactly one string argument");
        return nullptr;
    }

    try {
        const std::string text = GetStringArgument(env, args[0]);
        const std::vector<uint8_t> compressed = CompressBytes(text);
        const std::string payload = Base64Encode(compressed);

        napi_value result = nullptr;
        napi_create_object(env, &result);
        napi_set_named_property(env, result, "payload", CreateString(env, payload));
        napi_set_named_property(env, result, "originalByteLength", CreateUint32(env, static_cast<uint32_t>(text.size())));
        napi_set_named_property(env, result, "compressedByteLength", CreateUint32(env, static_cast<uint32_t>(compressed.size())));
        return result;
    } catch (const std::exception& error) {
        ThrowError(env, error.what());
        return nullptr;
    }
}

napi_value DecompressText(napi_env env, napi_callback_info info)
{
    size_t argc = 1;
    napi_value args[1] = {nullptr};
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);
    if (argc != 1) {
        ThrowError(env, "decompressText expects exactly one payload string argument");
        return nullptr;
    }

    try {
        const std::string payload = GetStringArgument(env, args[0]);
        const std::vector<uint8_t> bytes = Base64Decode(payload);
        const std::string text = DecompressBytes(bytes);
        return CreateString(env, text);
    } catch (const std::exception& error) {
        ThrowError(env, error.what());
        return nullptr;
    }
}
} // namespace

EXTERN_C_START
static napi_value Init(napi_env env, napi_value exports)
{
    napi_property_descriptor descriptors[] = {
        {"compressText", nullptr, CompressText, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"decompressText", nullptr, DecompressText, nullptr, nullptr, nullptr, napi_default, nullptr}
    };
    napi_define_properties(env, exports, sizeof(descriptors) / sizeof(descriptors[0]), descriptors);
    return exports;
}
EXTERN_C_END

static napi_module module = { 
    .nm_flags = 0,
    .nm_filename = nullptr,
    .nm_register_func = Init,
    .nm_modname = "questionbankcodec",
    .nm_priv = nullptr,
    .reserved = {0}
};

extern "C" __attribute__((constructor)) void RegisterQuestionBankCodecModule(void)
{
    napi_module_register(&module);
}