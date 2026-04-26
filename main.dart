import 'dart:convert';
import 'package:http/http.dart' as http;

import 'dart:io';

final String baseUrl =
    "https://api.telegram.org/bot${Platform.environment['BOT_TOKEN']}";

// =======================
// MEMORY
// =======================
final Map<String, String> userState = {};
final Map<String, Map<String, String>> userData = {};
final Map<String, List<int>> botMessages = {};
final Map<String, DateTime> lastAction = {};

const buttons = ["🚗 ШООПУР", "🧍‍♂️ ЖҮРГҮНЧҮ"];

void main() async {
  print("🚀 Seven Traveler Bot: FULL MODE (Cleaning + Clickable Tel)...");
  int offset = 0;

  while (true) {
    try {
      final res = await http.get(
        Uri.parse("$baseUrl/getUpdates?offset=$offset&timeout=20"),
      );
      final data = jsonDecode(res.body);
      if (data['ok'] != true || data['result'] == null) continue;

      for (var update in data['result']) {
        final updateId = update['update_id'];
        offset = updateId + 1;

        final message = update['message'];
        if (message == null) continue;

        final chatId = message['chat']['id'];
        final userId = message['from']['id'];
        final String key = "${chatId}_$userId";

        final text = message['text'] ?? "";
        final messageId = message['message_id'];
        final state = userState[key];

        // 1. УДАЛЕНИЕ ПРЯМЫХ СООБЩЕНИЙ (ФЛУДА)
        // Если это не кнопка и не команда старт — удаляем сразу
        if (!buttons.contains(text) && !text.startsWith("/start")) {
          await deleteMessage(chatId, messageId);
        }

        // 2. МОМЕНТАЛЬНОЕ УДАЛЕНИЕ (В процессе анкеты)
        if (state != null || buttons.contains(text)) {
          await deleteMessage(chatId, messageId);
        }

        // 3. СТАРТ И КНОПКИ
        if (text.startsWith("/start") ||
            (state == null && !buttons.contains(text))) {
          if (text.startsWith("/start")) {
            await deleteMessage(chatId, messageId);
            await cleanBotMessages(chatId, key);
            resetUser(key);
          }
          await sendButtons(chatId);
          continue;
        }

        lastAction[key] = DateTime.now();

        // =======================
        // ТАНДОО (ВЫБОР РОЛИ)
        // =======================
        if (text == "🚗 ШООПУР") {
          userState[key] = "driver_name";
          userData[key] = {};
          await sendMessage(chatId, key, "👤 <b>ШООПУР</b>\nАтыңызды жазыңыз:");
          continue;
        }
        if (text == "🧍‍♂️ ЖҮРГҮНЧҮ") {
          userState[key] = "passenger_name";
          userData[key] = {};
          await sendMessage(
            chatId,
            key,
            "👤 <b>ЖҮРГҮНЧҮ</b>\nАтыңызды жазыңыз:",
          );
          continue;
        }

        // =======================
        // ШООПУР FLOW
        // =======================
        if (state == "driver_name") {
          userData[key]!['name'] = text;
          userState[key] = "driver_phone";
          await sendMessage(
            chatId,
            key,
            "📞 Телефон номериңиз (мисалы: 700123456):",
          );
          continue;
        }
        if (state == "driver_phone") {
          userData[key]!['phone'] = text.replaceAll(
            RegExp(r'\D'),
            '',
          ); // Очистка от мусора
          userState[key] = "driver_from";
          await sendMessage(chatId, key, "📍 Каяктан:");
          continue;
        }
        if (state == "driver_from") {
          userData[key]!['from'] = text;
          userState[key] = "driver_to";
          await sendMessage(chatId, key, "🏁 Каяка:");
          continue;
        }
        if (state == "driver_to") {
          userData[key]!['to'] = text;
          userState[key] = "driver_car";
          await sendMessage(chatId, key, "🚘 Унаа маркасы:");
          continue;
        }
        if (state == "driver_car") {
          userData[key]!['car'] = text;
          userState[key] = "driver_price";
          await sendMessage(chatId, key, "💰 Баасы:");
          continue;
        }
        if (state == "driver_price") {
          userData[key]!['price'] = text;
          userState[key] = "driver_time";
          await sendMessage(chatId, key, "⏰ Убакыт:");
          continue;
        }
        if (state == "driver_time") {
          userData[key]!['time'] = text;
          final d = userData[key]!;
          // Чистим номер для ссылки
          final cleanPhone = d['phone']!.startsWith('0')
              ? d['phone']!.substring(1)
              : d['phone'];

          await sendFinalCard(
            chatId,
            "🚗 <b>ШООПУР</b>\n"
            "━━━━━━━━━━━━━━━\n"
            "<code>"
            "👤 Аты:     ${d['name']}\n"
            "</code>"
            "📞 Тел: <a href='tel:+996$cleanPhone'>+996$cleanPhone</a>\n"
            "<code>"
            "📍 Каяктан:  ${d['from']}\n"
            "🏁 Каяка:    ${d['to']}\n"
            "🚘 Унаа:     ${d['car']}\n"
            "💰 Баасы:    ${d['price']}\n"
            "⏰ Убакыт:   ${d['time']}\n"
            "</code>\n",
          );
          await cleanBotMessages(chatId, key);
          resetUser(key);
          continue;
        }

        // =======================
        // ЖҮРГҮНЧҮ FLOW
        // =======================
        if (state == "passenger_name") {
          userData[key]!['name'] = text;
          userState[key] = "passenger_phone";
          await sendMessage(chatId, key, "📞 Телефон номериңиз:");
          continue;
        }
        if (state == "passenger_phone") {
          userData[key]!['phone'] = text.replaceAll(RegExp(r'\D'), '');
          userState[key] = "passenger_from";
          await sendMessage(chatId, key, "📍 Каяктан:");
          continue;
        }
        if (state == "passenger_from") {
          userData[key]!['from'] = text;
          userState[key] = "passenger_to";
          await sendMessage(chatId, key, "🏁 Каяка:");
          continue;
        }
        if (state == "passenger_to") {
          userData[key]!['to'] = text;
          userState[key] = "passenger_time";
          await sendMessage(chatId, key, "⏰ Убакыт:");
          continue;
        }
        if (state == "passenger_time") {
          userData[key]!['time'] = text;
          userState[key] = "passenger_note";
          await sendMessage(chatId, key, "📝 Кошумча маалымат:");
          continue;
        }
        if (state == "passenger_note") {
          userData[key]!['note'] = text;
          final d = userData[key]!;
          final cleanPhone = d['phone']!.startsWith('0')
              ? d['phone']!.substring(1)
              : d['phone'];

          await sendFinalCard(
            chatId,
            "🧍‍♂️ <b>ЖҮРГҮНЧҮ</b>\n"
            "━━━━━━━━━━━━━━━\n"
            "<code>"
            "👤 Аты:     ${d['name']}\n"
            "</code>"
            "📞 Тел: <a href='tel:+996$cleanPhone'>+996$cleanPhone</a>\n"
            "<code>"
            "📍 Каяктан:  ${d['from']}\n"
            "🏁 Каяка:    ${d['to']}\n"
            "⏰ Убакыт:   ${d['time']}\n"
            "📝 Кошумча:  ${d['note']}\n"
            "</code>\n",
          );
          await cleanBotMessages(chatId, key);
          resetUser(key);
          continue;
        }
      }
    } catch (e) {
      print("❌ ERROR: $e");
    }
    await Future.delayed(Duration(milliseconds: 500));
  }
}

// =======================
// HELPERS
// =======================

Future<void> sendButtons(int chatId) async {
  await http.post(
    Uri.parse("$baseUrl/sendMessage"),
    body: {
      "chat_id": chatId.toString(),
      "text": "👋 <b>Seven Traveler</b>\nБаскычты колдлнуңуз:",
      "parse_mode": "HTML",
      "reply_markup": jsonEncode({
        "keyboard": [
          ["🚗 ШООПУР", "🧍‍♂️ ЖҮРГҮНЧҮ"],
        ],
        "resize_keyboard": true,
      }),
    },
  );
}

Future<void> sendMessage(int chatId, String key, String text) async {
  final res = await http.post(
    Uri.parse("$baseUrl/sendMessage"),
    body: {
      "chat_id": chatId.toString(),
      "text": text,
      "parse_mode": "HTML", // Теперь сообщения бота поддерживают жирный шрифт
    },
  );
  final data = jsonDecode(res.body);
  if (data['ok'] == true) {
    botMessages[key] ??= [];
    botMessages[key]!.add(data['result']['message_id']);
  }
}

Future<void> sendFinalCard(int chatId, String text) async {
  await http.post(
    Uri.parse("$baseUrl/sendMessage"),
    body: {
      "chat_id": chatId.toString(),
      "text": text,
      "parse_mode": "HTML",
      "disable_web_page_preview": "true",
    },
  );
}

Future<void> cleanBotMessages(int chatId, String key) async {
  final msgs = List<int>.from(botMessages[key] ?? []);
  for (var id in msgs) {
    await deleteMessage(chatId, id);
  }
  botMessages[key] = [];
}

Future<void> deleteMessage(int chatId, int messageId) async {
  try {
    await http.post(
      Uri.parse("$baseUrl/deleteMessage"),
      body: {"chat_id": chatId.toString(), "message_id": messageId.toString()},
    );
  } catch (e) {
    print("Ошибка удаления: $e");
  }
}

void resetUser(String key) {
  userState.remove(key);
  userData.remove(key);
}
