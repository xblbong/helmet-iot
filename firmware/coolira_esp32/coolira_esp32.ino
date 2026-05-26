#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>
#include <DHT.h>
#include <math.h>

// PIN Definitions
#define DHTPIN 4          // DHT22 data pin
#define DHTTYPE DHT22     // Sensor type DHT 22
#define FAN_PWM_PIN 5     // PWM Pin to MOSFET driving fan
#define BATTERY_ADC_PIN 2 // Analog Pin reading battery voltage via voltage divider

// PWM parameters
#define PWM_FREQ 5000
#define PWM_CHAN 0
#define PWM_RES 8         // 8-bit resolution (0-255)

// BLE UUID definitions
#define SERVICE_UUID           "0000ffe0-0000-1000-8000-00805f9b34fb"
#define CHARACTERISTIC_UUID    "0000ffe1-0000-1000-8000-00805f9b34fb"

// Globals
DHT dht(DHTPIN, DHTTYPE);
BLEServer* pServer = nullptr;
BLECharacteristic* pCharacteristic = nullptr;
bool deviceConnected = false;
bool oldDeviceConnected = false;

// System States
float temperature = 0.0;
float humidity = 0.0;
float heatIndex = 0.0;
int fanSpeedIndex = 0;       // 0=OFF, 1=LOW, 2=MED, 3=HIGH
bool fanAutoMode = true;     // AI auto speed control
int batteryPercent = 100;
bool isCharging = false;
unsigned long lastUpdate = 0;
const unsigned long interval = 5000; // 5 seconds readings

// Local Heat Index Calculation (Rothfusz Formula)
float calculateHeatIndex(float T, float R) {
  float tf = T * 9.0 / 5.0 + 32.0; // Celsius to Fahrenheit
  float hi = 0.5 * (tf + 61.0 + ((tf - 68.0) * 1.2) + (R * 0.094));

  if (hi >= 80.0) {
    hi = -42.379 +
         2.04901523 * tf +
         10.14333127 * R -
         0.22475541 * tf * R -
         0.00683783 * tf * tf -
         0.05481717 * R * R +
         0.00122874 * tf * tf * R +
         0.00085282 * tf * R * R -
         0.00000199 * tf * tf * R * R;

    if (R < 13 && tf >= 80 && tf <= 112) {
      float adj = ((13 - R) / 4) * sqrt((17 - abs(tf - 95)) / 17);
      hi -= adj;
    } else if (R > 85 && tf >= 80 && tf <= 87) {
      float adj = ((R - 85) / 10) * ((87 - tf) / 5);
      hi += adj;
    }
  }
  return (hi - 32.0) * 5.0 / 9.0; // Fahrenheit to Celsius
}

// Adjust physical fan speed via PWM
void setFanSpeed(int index) {
  fanSpeedIndex = index;
  int dutyCycle = 0;
  switch (index) {
    case 1: dutyCycle = 80;  break; // LOW (approx 30% speed)
    case 2: dutyCycle = 160; break; // MEDIUM (approx 60% speed)
    case 3: dutyCycle = 255; break; // HIGH (100% speed)
    case 0:
    default: dutyCycle = 0;   break; // OFF
  }
  
  #if defined(ESP32)
    ledcWrite(PWM_CHAN, dutyCycle);
  #else
    analogWrite(FAN_PWM_PIN, dutyCycle);
  #endif
}

// Automatic hardware safety loop
void runAutoFanLogic() {
  if (!fanAutoMode) return;

  if (heatIndex < 32.0) {
    setFanSpeed(0); // OFF
  } else if (heatIndex < 38.0) {
    setFanSpeed(1); // LOW
  } else if (heatIndex < 42.0) {
    setFanSpeed(2); // MEDIUM
  } else {
    setFanSpeed(3); // HIGH
  }
}

// Read Battery ADC
void updateBatteryStatus() {
  int sensorValue = analogRead(BATTERY_ADC_PIN);
  // Assume a voltage divider and a 3.7V LiPo battery.
  // 4.2V fully charged, 3.2V discharged.
  float voltage = sensorValue * (3.3 / 4095.0) * 2.0; // multiplier based on divider
  float percent = (voltage - 3.2) / (4.2 - 3.2) * 100.0;
  batteryPercent = constrain((int)percent, 0, 100);
  
  // Charging state read (assume high on a charging pin or voltage above battery ceiling)
  isCharging = (voltage > 4.25); 
}

// BLE Callbacks
class ServerCallbacks: public BLEServerCallbacks {
  void onConnect(BLEServer* pServer) {
    deviceConnected = true;
  };

  void onDisconnect(BLEServer* pServer) {
    deviceConnected = false;
  }
};

class CharacteristicCallbacks: public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic *pChar) {
    std::string rxValue = pChar->getValue();
    if (rxValue.length() > 0) {
      // Incoming commands from mobile: {"fan":X, "auto":Y}
      String data = String(rxValue.c_str());
      
      // Basic JSON parsing without heavy libraries
      int fanIdx = data.indexOf("\"fan\":");
      int autoIdx = data.indexOf("\"auto\":");
      
      if (fanIdx != -1) {
        int val = data.substring(fanIdx + 6, fanIdx + 7).toInt();
        if (val >= 0 && val <= 3) {
          fanSpeedIndex = val;
          if (!fanAutoMode) {
            setFanSpeed(fanSpeedIndex);
          }
        }
      }
      
      if (autoIdx != -1) {
        int val = data.substring(autoIdx + 7, autoIdx + 8).toInt();
        fanAutoMode = (val == 1);
        if (fanAutoMode) {
          runAutoFanLogic();
        } else {
          setFanSpeed(fanSpeedIndex);
        }
      }
    }
  }
};

void setup() {
  Serial.begin(115200);
  
  // Set up DHT Sensor
  dht.begin();

  // Set up PWM Pin
  #if defined(ESP32)
    ledcSetup(PWM_CHAN, PWM_FREQ, PWM_RES);
    ledcAttachPin(FAN_PWM_PIN, PWM_CHAN);
  #else
    pinMode(FAN_PWM_PIN, OUTPUT);
  #endif
  
  setFanSpeed(0); // Initialize fan to OFF
  
  // Initialize BLE
  BLEDevice::init("COOLIRA_HELMET");
  
  pServer = BLEDevice::createServer();
  pServer->setCallbacks(new ServerCallbacks());
  
  BLEService *pService = pServer->createService(SERVICE_UUID);
  
  pCharacteristic = pService->createCharacteristic(
                      CHARACTERISTIC_UUID,
                      BLECharacteristic::PROPERTY_READ |
                      BLECharacteristic::PROPERTY_WRITE |
                      BLECharacteristic::PROPERTY_NOTIFY
                    );
                    
  pCharacteristic->setCallbacks(new CharacteristicCallbacks());
  pCharacteristic->addDescriptor(new BLE2902());
  
  pService->start();
  
  BLEAdvertising *pAdvertising = BLEDevice::getAdvertising();
  pAdvertising->addServiceUUID(SERVICE_UUID);
  pAdvertising->setScanResponse(true);
  pAdvertising->setMinPreferred(0x06);  
  pAdvertising->setMinPreferred(0x12);  
  BLEDevice::startAdvertising();
  
  Serial.println("COOLIRA BLE Helmet initialized and advertising.");
}

void loop() {
  // Disconnect handling
  if (!deviceConnected && oldDeviceConnected) {
    delay(500); // Wait for BLE stack
    pServer->startAdvertising(); // Restart advertising
    Serial.println("Bluetooth disconnected, advertising started.");
    oldDeviceConnected = deviceConnected;
    
    // Safety check: force back to Auto Mode to protect user if phone disconnected
    fanAutoMode = true; 
  }
  
  if (deviceConnected && !oldDeviceConnected) {
    Serial.println("Bluetooth client connected.");
    oldDeviceConnected = deviceConnected;
  }

  // Periodic Telemetry Loop
  unsigned long currentMillis = millis();
  if (currentMillis - lastUpdate >= interval) {
    lastUpdate = currentMillis;

    // Read DHT22 Sensors
    float t = dht.readTemperature();
    float h = dht.readHumidity();

    if (!isnan(t) && !isnan(h)) {
      temperature = t;
      humidity = h;
      heatIndex = calculateHeatIndex(temperature, humidity);
    } else {
      Serial.println("Error: Failed to read from DHT sensor!");
    }

    updateBatteryStatus();
    runAutoFanLogic();

    // Pack telemetry into JSON and notify BLE client
    if (deviceConnected) {
      String jsonPayload = "{\"t\":" + String(temperature, 1) + 
                           ",\"h\":" + String(humidity, 1) + 
                           ",\"hi\":" + String(heatIndex, 1) + 
                           ",\"fan\":" + String(fanSpeedIndex) + 
                           ",\"bat\":" + String(batteryPercent) + 
                           ",\"chg\":" + String(isCharging ? "true" : "false") + 
                           ",\"ts\":\"" + String(millis()) + "\"}";
      
      pCharacteristic->setValue(jsonPayload.c_str());
      pCharacteristic->notify();
      Serial.println("Notified packet: " + jsonPayload);
    }
  }
}
