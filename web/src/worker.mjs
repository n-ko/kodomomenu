import OpenAI from 'openai';


export default {
async fetch(request, env) {
const url = new URL(request.url);
if (url.pathname !== '/recommend' || request.method !== 'POST') {
return new Response('Not found', { status: 404 });
}


// ---- Rate limit: 1 IP × 1 JST 日付で 3 回 ----
const ip = request.headers.get('CF-Connecting-IP') || '0.0.0.0';
const now = new Date();
const jst = new Date(now.toLocaleString('en-US', { timeZone: 'Asia/Tokyo' }));
const y = jst.getFullYear();
const m = String(jst.getMonth() + 1).padStart(2, '0');
const d = String(jst.getDate()).padStart(2, '0');
const key = `limit:${y}-${m}-${d}:${ip}`;
const nextMidnightJST = new Date(jst);
nextMidnightJST.setHours(24, 0, 0, 0);
const ttl = Math.max(60, Math.floor((nextMidnightJST - jst) / 1000));


const countStr = await env.MENU_LIMITS.get(key);
const count = countStr ? parseInt(countStr, 10) : 0;
if (count >= 3) {
return new Response(JSON.stringify({ error: '今日は上限に達しました（3回まで）' }), {
status: 429,
headers: corsHeaders(),
});
}
const body = await request.json().catch(() => ({}));
const mode = body.mode === 'buy' ? 'buy' : 'cook';


const openai = new OpenAI({ apiKey: env.OPENAI_API_KEY });


const prompt = mode === 'cook'
? [
'親向け。子ども(目安3–10歳)の夕食。',
'条件: 15分以内、洗い物少なめ、包丁最小。',
'出力: 箇条書きで短く。主菜+副菜1つ、材料、手順(3–5行)、目安費用、取り分けヒント。',
].join('\n')
: [
'親向け。今日は作らない。コンビニ/スーパーの出来合いで献立提案。',
'出力: 主食+タンパク+野菜+汁物の組合せを1セット。店舗例、目安費用、栄養バランスの一言を箇条書きで短く。',
].join('\n');


const res = await openai.responses.create({
model: 'gpt-4.1-mini',
instructions: 'あなたは日本の家庭向け栄養士。日本語で、冗長にせず、子どもが食べやすい提案だけを端的に出力。',
input: prompt,
max_output_tokens: 400,
});


// 増分を保存（TTL はJSTの翌0時まで）
await env.MENU_LIMITS.put(key, String(count + 1), { expirationTtl: ttl });


return new Response(
JSON.stringify({ mode, summary: res.output_text }),
{ headers: corsHeaders() },
);
},
};

function corsHeaders() {
return {
'content-type': 'application/json; charset=utf-8',
'access-control-allow-origin': '*',
'access-control-allow-headers': 'content-type',
};
}