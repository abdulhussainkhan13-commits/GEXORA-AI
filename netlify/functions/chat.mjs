// GEXORA AI - Gemini-powered Netlify function
// Configure GEMINI_API_KEY in Netlify environment variables. Never put keys in this file.
const json = (statusCode, payload) => ({
  statusCode,
  headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store" },
  body: JSON.stringify(payload)
});

export const handler = async (event) => {
  if (event.httpMethod !== "POST") return json(405, { error: "Method not allowed. Please send a POST request." });

  const apiKey = process.env.GEMINI_API_KEY || process.env.GOOGLE_API_KEY;
  if (!apiKey) return json(503, { error: "GEXORA AI is not connected yet. Add GEMINI_API_KEY in Netlify site environment variables." });

  let data;
  try { data = JSON.parse(event.body || "{}"); }
  catch { return json(400, { error: "Invalid request format." }); }

  const message = String(data.message || data.prompt || data.question || data.input || "").trim();
  if (!message) return json(400, { error: "Please enter a question." });
  if (message.length > 12000) return json(413, { error: "Your message is too long. Please shorten it and try again." });

  const model = process.env.GEMINI_MODEL || "gemini-3.8-flash";
  const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;

  try {
    const upstream = await fetch(endpoint, {
      method: "POST",
      headers: { "Content-Type": "application/json", "x-goog-api-key": apiKey },
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: "You are GEXORA AI, a careful finance and accounting assistant. Help with bookkeeping, invoices, accounts receivable/payable, reconciliation, reporting, and general business finance. Explain calculations clearly. Do not invent account balances, transactions, tax rules, or bank activity. State when information is missing. For tax, legal, investment, or regulated financial decisions, explain limitations and recommend checking a qualified professional. Reply in the language used by the user (Tamil, English, Arabic, or Hindi)." }] },
        contents: [{ role: "user", parts: [{ text: message }] }],
        generationConfig: { temperature: 0.3, maxOutputTokens: 1200 }
      })
    });

    let result;
    try { result = await upstream.json(); }
    catch { return json(502, { error: "The AI service returned an unreadable response. Please try again." }); }

    if (!upstream.ok) return json(upstream.status >= 500 ? 502 : upstream.status, {
      error: result?.error?.message || "Gemini could not complete the request. Please try again."
    });

    const answer = (result?.candidates?.[0]?.content?.parts || [])
      .map(part => typeof part.text === "string" ? part.text : "").join("").trim();
    if (!answer) return json(502, { error: result?.promptFeedback?.blockReason
      ? "Gemini could not answer this request because it was blocked by its safety checks."
      : "Gemini returned an empty answer. Please try asking in a different way." });

    return json(200, { reply: answer, answer, text: answer });
  } catch {
    return json(502, { error: "Could not connect to the AI service. Please try again shortly." });
  }
};
