import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import '../models/sleep_telemetry.dart';

class MqttService {
  MqttServerClient? _client;
  bool isConnected = false;

  Future<bool> connect({
    required String broker,
    required int port,
    required String topic,
    required Function(SleepTelemetryData data) onDataReceived,
  }) async {
    try {
      disconnect();
      final clientId =
          'smartsleep_app_${DateTime.now().millisecondsSinceEpoch % 100000}';
      final client = MqttServerClient(broker, clientId);
      client.port = port;
      client.keepAlivePeriod = 20;
      client.logging(on: false);
      client.onDisconnected = () {
        isConnected = false;
      };

      final connMessage = MqttConnectMessage()
          .withClientIdentifier(clientId)
          .startClean()
          .withWillQos(MqttQos.atLeastOnce);
      client.connectionMessage = connMessage;

      await client.connect();

      if (client.connectionStatus?.state == MqttConnectionState.connected) {
        _client = client;
        isConnected = true;
        client.subscribe(topic, MqttQos.atMostOnce);

        client.updates?.listen((List<MqttReceivedMessage<MqttMessage>> c) {
          try {
            final recMess = c[0].payload as MqttPublishMessage;
            final pt = MqttPublishPayload.bytesToStringAsString(
                recMess.payload.message);
            final Map<String, dynamic> jsonMap = jsonDecode(pt);
            final freshData = SleepTelemetryData.fromJson(jsonMap);
            onDataReceived(freshData);
          } catch (e) {
            debugPrint('[MQTT Parse Error]: $e');
          }
        });
        return true;
      }
    } catch (e) {
      debugPrint('[MQTT Connect Error]: $e');
      isConnected = false;
    }
    return false;
  }

  void publishCommand({
    required String commandTopic,
    required String action,
  }) {
    if (isConnected && _client != null) {
      try {
        final builder = MqttClientPayloadBuilder();
        builder.addString(jsonEncode({'cmd': action}));
        _client!.publishMessage(
            commandTopic, MqttQos.atLeastOnce, builder.payload!);
      } catch (e) {
        debugPrint('[MQTT Publish Error]: $e');
      }
    }
  }

  void disconnect() {
    try {
      _client?.disconnect();
    } catch (_) {}
    isConnected = false;
  }
}
