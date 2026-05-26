import http from 'https';

export interface UserProfile {
  name: string;
  age: number;
  gender: string;
  scalpType: string;
  hairType: string;
  ridingFrequency: string;
  avgDurationHours: number;
}

export interface SessionStats {
  durationInMinutes: number;
  avgTemperature: number;
  avgHumidity: number;
  riskScore: number;
  alertCount: number;
}

export class AiService {
  /**
   * Generates personalized scalp hygiene and heat stress recommendations
   */
  static async getRecommendation(profile: UserProfile, stats: SessionStats): Promise<string> {
    const prompt = this.buildPrompt(profile, stats);

    // 1. Try Claude if API key is present
    if (process.env.CLAUDE_API_KEY) {
      try {
        return await this.callClaudeApi(process.env.CLAUDE_API_KEY, prompt);
      } catch (err) {
        console.error("Claude API call failed, trying fallback:", err);
      }
    }

    // 2. Try Gemini if API key is present
    if (process.env.GEMINI_API_KEY) {
      try {
        return await this.callGeminiApi(process.env.GEMINI_API_KEY, prompt);
      } catch (err) {
        console.error("Gemini API call failed, trying fallback:", err);
      }
    }

    // 3. High-fidelity Local Mock Fallback
    return this.generateMockAdvice(profile, stats);
  }

  private static buildPrompt(profile: UserProfile, stats: SessionStats): string {
    return `
      Anda adalah Agen AI Konsultan Kesehatan Kulit Kepala (COOLIRA Health Advisory Agent) untuk pengendara motor.
      Berikan analisis kesehatan dan rekomendasi kebersihan kulit kepala terpersonalisasi dalam Bahasa Indonesia.
      
      Profil Pengendara:
      - Nama: ${profile.name}
      - Usia: ${profile.age} tahun
      - Jenis Kelamin: ${profile.gender}
      - Tipe Kulit Kepala: ${profile.scalpType}
      - Tipe Rambut: ${profile.hairType}
      - Frekuensi Berkendara: ${profile.ridingFrequency}
      - Rata-rata Durasi Berkendara Harian: ${profile.avgDurationHours} jam/hari
      
      Statistik Perjalanan Baru Selesai:
      - Durasi: ${stats.durationInMinutes.toFixed(1)} menit
      - Suhu Rata-rata: ${stats.avgTemperature.toFixed(1)}°C
      - Kelembapan Rata-rata: ${stats.avgHumidity.toFixed(0)}%
      - Malassezia Risk Score (Skor Risiko Jamur Kulit Kepala): ${stats.riskScore.toFixed(0)}/100
      - Jumlah Warning Heat Stress Terpicu: ${stats.alertCount} kali
      
      Berikan respon terstruktur dengan nada profesional medis, empati, dan praktis:
      1. Ringkasan singkat kondisi perjalanan pengendara (apakah sejuk/panas/lembab).
      2. Dampak mikroklimat tersebut pada tipe kulit kepala ${profile.scalpType} miliknya.
      3. Saran keramas konkret (frekuensi, bahan aktif sampo yang disarankan seperti Ketoconazole, ZPT, atau Selenium Sulfida sesuai tingkat risiko).
      4. Tips perawatan helm (seperti pencucian liner, ventilasi) dan waktu istirahat berkendara.
      
      Jawab dalam markdown yang rapi tanpa kata-kata intro formalitas berlebih.
    `;
  }

  private static callClaudeApi(apiKey: string, prompt: string): Promise<string> {
    return new Promise((resolve, reject) => {
      const data = JSON.stringify({
        model: "claude-3-haiku-20240307",
        max_tokens: 1000,
        messages: [{ role: "user", content: prompt }],
      });

      const options = {
        hostname: 'api.anthropic.com',
        port: 443,
        path: '/v1/messages',
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-api-key': apiKey,
          'anthropic-version': '2023-06-01',
          'Content-Length': data.length
        }
      };

      const req = http.request(options, (res) => {
        let body = '';
        res.on('data', (chunk) => body += chunk);
        res.on('end', () => {
          try {
            const parsed = JSON.parse(body);
            if (parsed.content && parsed.content[0] && parsed.content[0].text) {
              resolve(parsed.content[0].text);
            } else {
              reject(new Error("Unexpected response structure: " + body));
            }
          } catch (e) {
            reject(e);
          }
        });
      });

      req.on('error', reject);
      req.write(data);
      req.end();
    });
  }

  private static callGeminiApi(apiKey: string, prompt: string): Promise<string> {
    return new Promise((resolve, reject) => {
      const data = JSON.stringify({
        contents: [{ parts: [{ text: prompt }] }]
      });

      const options = {
        hostname: 'generativelanguage.googleapis.com',
        port: 443,
        path: `/v1beta/models/gemini-1.5-flash:generateContent?key=${apiKey}`,
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Content-Length': data.length
        }
      };

      const req = http.request(options, (res) => {
        let body = '';
        res.on('data', (chunk) => body += chunk);
        res.on('end', () => {
          try {
            const parsed = JSON.parse(body);
            if (parsed.candidates && parsed.candidates[0] && parsed.candidates[0].content && parsed.candidates[0].content.parts[0].text) {
              resolve(parsed.candidates[0].content.parts[0].text);
            } else {
              reject(new Error("Unexpected response structure: " + body));
            }
          } catch (e) {
            reject(e);
          }
        });
      });

      req.on('error', reject);
      req.write(data);
      req.end();
    });
  }

  private static generateMockAdvice(profile: UserProfile, stats: SessionStats): string {
    const risk = stats.riskScore;
    const name = profile.name;
    const scalp = profile.scalpType;

    let analysis = '';
    let recommendations = '';

    if (risk <= 30) {
      analysis = `Perjalanan Anda selama **${stats.durationInMinutes.toFixed(0)} menit** berjalan dalam kondisi mikroklimat helm yang aman. Suhu rata-rata **${stats.avgTemperature.toFixed(1)}°C** dan kelembapan **${stats.avgHumidity.toFixed(0)}%** tergolong ideal. Untuk tipe kulit kepala **${scalp}** Anda, kondisi ini tidak memicu penumpukan sebum berlebih atau kelembapan oklusif.`;
      recommendations = `
### Rekomendasi Kebersihan & Perawatan:
1. **Pola Keramas**: Lakukan keramas rutin 2-3 kali seminggu menggunakan sampo harian yang ringan untuk membersihkan sisa debu jalanan.
2. **Perawatan Helm**: Anginkan helm di tempat ber-ventilasi baik setelah digunakan agar sisa keringat minimal menguap sepenuhnya.
3. **Pencucian Liner**: Cuci pelapis busa dalam helm (liner) minimal 1 kali sebulan untuk menjaga kesegaran serat kain.
4. **Jeda Istirahat**: Kondisi termal aman, namun tetap istirahat berkendara setiap 2 jam untuk melepas lelah kognitif Anda.
      `;
    } else if (risk <= 60) {
      analysis = `Selama **${stats.durationInMinutes.toFixed(0)} menit** berkendara, kelembapan dalam helm Anda cukup tinggi (**${stats.avgHumidity.toFixed(0)}%**) meskipun suhunya hangat (**${stats.avgTemperature.toFixed(1)}°C**). Bagi kulit kepala **${scalp}**, kelembapan oklusif ini mulai mencairkan minyak alami (sebum) kulit kepala, menciptakan media tumbuh awal bagi flora jamur kulit kepala *Malassezia furfur*.`;
      recommendations = `
### Rekomendasi Kebersihan & Perawatan:
1. **Pola Keramas**: Keramaslah setiap hari atau minimal 1 kali setelah perjalanan jauh. Hindari menggunakan helm saat rambut masih basah setelah keramas.
2. **Pemilihan Sampo**: Gunakan sampo bebas kondisioner yang mengandung menthol atau tea tree oil untuk mengontrol sebum berlebih.
3. **Perawatan Helm**: Semprotkan cairan sanitizer khusus helm (alkohol/antibakteri ringan) 2 kali seminggu, lalu anginkan di bawah sinar matahari secara tidak langsung.
4. **Proteksi Tambahan**: Gunakan pelapis kepala (riding balaclava/buff) berbahan katun tipis yang menyerap keringat, dan cuci balaclava tersebut setiap selesai digunakan.
      `;
    } else if (risk <= 80) {
      analysis = `Perjalanan ini memberikan beban termal tinggi bagi kepala Anda. Suhu rata-rata dalam helm mencapai **${stats.avgTemperature.toFixed(1)}°C** dengan kelembapan sangat tinggi (**${stats.avgHumidity.toFixed(0)}%**), memicu **${stats.alertCount} kali peringatan heat stress**. Pada kulit kepala **${scalp}**, keringat asam dan kelembapan tinggi ini melemahkan pertahanan epidermis kulit kepala, merangsang jamur *Malassezia* berkembang biak secara aktif yang dapat memicu ketombe basah (dermatitis seboroik) dan rasa gatal persisten.`;
      recommendations = `
### Rekomendasi Kebersihan & Perawatan:
1. **Pola Keramas**: Wajib keramas setiap hari setelah berkendara. Gunakan sampo anti-ketombe OTC yang mengandung **Zinc Pyrithione (ZPT)** atau **Selenium Sulfida** 2-3 kali seminggu. Biarkan busa sampo menempel di kulit kepala selama 3 menit sebelum dibilas bersih.
2. **Manajemen Kipas**: Selama berkendara, buka ventilasi helm dan pastikan kipas COOLIRA Anda disetel pada kecepatan **MEDIUM** atau **HIGH** secara kontinu untuk membantu penguapan keringat.
3. **Perawatan Helm**: Cuci pelapis dalam helm seminggu sekali. Miliki minimal 2 set pelapis cadangan agar dapat bergantian.
4. **Jeda Istirahat**: Batasi berkendara kontinu maksimal **1,5 jam**. Berhentilah selama 10 menit, buka helm, dan biarkan kulit kepala mendapatkan sirkulasi udara segar.
      `;
    } else {
      analysis = `Kondisi perjalanan Anda masuk dalam kategori **KRITIS**. Suhu rata-rata helm mencapai **${stats.avgTemperature.toFixed(1)}°C** dan kelembapan sangat oklusif (**${stats.avgHumidity.toFixed(0)}%**), memicu **${stats.alertCount} kali peringatan bahaya ekstrem**. Bagi tipe kulit kepala **${scalp}** Anda, ini adalah lingkungan biofilm ideal untuk proliferasi masif jamur *Malassezia furfur*, berisiko tinggi memicu iritasi parah, eritema (kemerahan), sisik ketombe tebal kekuningan, bahkan kerontokan rambut akibat folikulitis.`;
      recommendations = `
### Rekomendasi Tindakan Medis & Kebersihan:
1. **Terapi Sampo Medis**: Gunakan sampo medis yang mengandung **Ketoconazole 2%** (bisa dibeli di apotek) sebanyak 2-3 kali seminggu selama 2-4 minggu. Di hari lainnya, gunakan sampo bayi yang sangat lembut.
2. **Keringkan Rambut**: Wajib mengeringkan rambut 100% (bisa menggunakan hair dryer mode dingin) sebelum memakai helm. Menggunakan helm dalam kondisi rambut basah akan melipatgandakan populasi jamur dalam 30 menit.
3. **Sanitasi Helm Total**: Lepaskan seluruh busa helm dan cuci bersih dengan detergen antiseptik. Jemur hingga benar-benar kering sebelum dirakit kembali.
4. **Manajemen Istirahat & Mitigasi**: Istirahatkan kepala Anda setiap **45 menit berkendara**. Berhentilah di tempat teduh, minum air dingin untuk menurunkan suhu tubuh, dan buka helm.
5. **Konsultasi Dermatologis**: Jika gatal terasa sangat mengganggu dan kulit kepala bersisik merah, segera periksakan ke dokter spesialis kulit (dermatologis) untuk pengobatan kortikosteroid topikal jangka pendek.
      `;
    }

    return `
## Analisis AI Advisory Agent:
Halo **${name}** (Usia ${profile.age} tahun), berikut hasil analisis perjalanan Anda:

${analysis}

${recommendations}
    `.trim();
  }
}
