import * as functions from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import CORS from "cors";
import OpenAI from "openai";


admin.initializeApp();
const db = admin.firestore();
const cors = CORS({origin: true});


/**
 * JSTの日付(YYYY-MM-DD)を返す
 * ※ Cloud FunctionsはUTCなので、Intl.DateTimeFormatで変換
 * ※ FirestoreのTimestampはUTCなので、Firestore側で変換する方法もある
 * ※ FirestoreのTTLポリシーを設定する場合は、dateフィールドをTTL対象にする
 * ※ FirestoreのTTLポリシーは日付のみでは設定できないため、dateフィールドを追加し、更新時にセットする
 * ※ FirestoreのTTLポリシーは1日1回深夜に実行されるため、dateフィールドを使う場合は毎日更新する必要がある
 * * ※ FirestoreのTTLポリシーは最大で90日後に削除されるため、dateフィールドを使う場合は90日以上前のデータは手動で削除する必要がある
 * @return {string} JSTの日付(YYYY-MM-DD)
 * @example "2024-06-01"
 */
function jstDate() {
  const fmt = new Intl.DateTimeFormat("ja-JP", {
    timeZone: "Asia/Tokyo",
    year: "numeric", month: "2-digit", day: "2-digit",
  });
  const parts = fmt.formatToParts(new Date());
  const y = parts.find((p) => p.type === "year")?.value ?? "";
  const m = parts.find((p) => p.type === "month")?.value.padStart(2, "0") ?? "";
  const d = parts.find((p) => p.type === "day")?.value.padStart(2, "0") ?? "";
  return `${y}-${m}-${d}`;
}

// --- メイン処理 ---
// POSTのみ、CORS対応、最大3回まで
// リクエスト例: {mode: "cook"|"buy", test: true|false}、ヘッダーにx-test-token: "任意の文字列"
// レスポンス例: {mode: "cook"|"buy", summary: "提案テキスト"}
// エラー例: {error: "エラーメッセージ"}
// 注意: OpenAIのAPIキーはGoogle CloudのSecret Managerで管理し、環境変数OPENAI_API_KEYに設定すること
// 注意: テストモード用のトークンもSecret Managerで管理し、環境変数TEST_TOKENに設定すること
// 注意: Firestoreのコレクション"limits"を使用するため、Firestoreを有効にしておくこと
// 注意: Firestoreのドキュメントは{count: number, updatedAt: Timestamp, date: string}の形式で保存される
// 注意: FirestoreのTTLポリシーを設定する場合は、dateフィールドをTTL対象にすること
// 注意: FirestoreのTTLポリシーは最大で90日後に削除されるため、dateフィールドを使う場合は90日以上前のデータは手動で削除する必要がある
// 注意: IPアドレスはx-forwarded-forヘッダーから取得し、なければソケットのリモートアドレスを使用すること
// 注意: IPアドレスが取得できない場合は"0.0.0.0"を使用すること

export const recommend = functions.onRequest({
  region: "asia-northeast1",
  secrets: ["OPENAI_API_KEY", "TEST_TOKEN"],
}, async (req, res) => {
  return cors(req, res, async () => {
    res.set("Access-Control-Allow-Origin", "*");
    res.set("Access-Control-Allow-Headers", "content-type");
    if (req.method === "OPTIONS") {
      res.status(204).send("");
      return;
    }
    if (req.method !== "POST") {
      res.status(405).send("Method Not Allowed");
      return;
    }

    // --- テストモード判定（固定値を返す） ---
    const isTest = req.body?.test === true;
    const token = (req.headers["x-test-token"] as string | undefined) ?? "";
    if (isTest && token && token === process.env.TEST_TOKEN) {
      const mode = req.body?.mode === "buy" ? "buy" : "cook";
      const fixed =
        mode === "cook" ?
          "【テスト】主菜: サケのムニエル / 副菜: きゅうりスティック\n材料: サケ切り身, 塩こしょう, 小麦粉, バター\n手順: 1) 塩こしょう→小麦粉 2) バターで両面3分 3) 皿に盛る\n費用目安: 約300円/人\nヒント: 小骨に注意" :
          "【テスト】主食: おにぎり(鮭) / たんぱく: 唐揚げ / 野菜: カットサラダ / 汁物: 即席みそ汁\n店舗例: コンビニ各社\n費用目安: 400–600円\n栄養: たんぱく＋野菜を意識";
      res.json({mode, summary: fixed});
      return; // ここで終了（課金ゼロ、カウント増えない）
    }
    // --- ここまでテストモード判定 ---

    try {
      const mode = req.body?.mode === "buy" ? "buy" : "cook";
      // --- ユーザー識別（IPアドレス or uid）---
      // 注意: IPアドレスはx-forwarded-forヘッダーから取得し、なければソケットのリモートアドレスを使用すること
      const uid = (req.body?.uid as string) || (req.headers["x-forwarded-for"] as string || "0.0.0.0").split(",")[0].trim();
      // const ip = (req.headers["x-forwarded-for"] as string || req.socket.remoteAddress || "0.0.0.0").split(",")[0].trim();
      const today = jstDate();
      const key = `${jstDate()}_${uid}`;


      // ---- Firestoreで回数取得・更新（最大3回）----
      const ref = db.collection("limits").doc(key);
      const snap = await ref.get();
      const used = (snap.exists ? (snap.data()!.count as number) : 0) || 0;
      if (used >= 3) {
        res.status(429).json({error: "今日は上限に達しました（3回まで）"});
        return;
      }


      const client = new OpenAI({apiKey: process.env.OPENAI_API_KEY});
      const prompt = mode === "cook" ?
        [
          "野菜嫌いな子ども(3–10歳)の夕食。",
          "条件: 15分以内、子どもが喜ぶ。",
          "出力: 箇条書きで短く。主菜+副菜1つ、材料、手順(3–5行)、材料の代用案を1行。味変案を1行。",
        ].join("\n") :
        [
          "野菜嫌いな子ども(3–10歳)の夕食。コンビニ/スーパーの商品で献立提案。",
          "条件：子供が好きなもの。今日の天気や気温を考慮して。冷凍食品も可。",
          "出力: 主食+おかず+野菜+汁物。",
        ].join("\n");


      const r = await client.responses.create({
        model: "gpt-4.1-mini",
        instructions: "あなたは日本の家庭向け栄養士。日本語で端的に。",
        input: prompt,
        max_output_tokens: 400,
      });


      await ref.set({
        count: used + 1,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        date: today, // TTLポリシーを設定する場合はこのフィールドをTTL対象に
      }, {merge: true});


      res.json({mode, summary: r.output_text});
    } catch (e: any) {
      console.error(e);
      res.status(500).json({error: "server_error"});
    }
  });
});
