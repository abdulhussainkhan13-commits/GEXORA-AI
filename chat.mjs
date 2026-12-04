export default async (request) => {
  const headers = {
    "Content-Type": "application/json; charset=utf-8",
    "Cache-Control": "no-store",
  };

  if (request.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405, headers,
    });
  }

  const apiKey = process.env.OPENAI_API_KEY;
  if (!apiKey) {
    return new Response(JSON.stringify({
      error: "Server setup incomplete: OPENAI_API_KEY is not available to Netlify Functions. Check its Functions scope and redeploy."
    }), { status: 503, headers });
  }

  try {
    const body = await request.json();
    const message = typeof body.message === "string" ? body.message.trim() : "";
    if (!message || message.length > 4000) {
      return new Response(JSON.stringify({ error: "Please enter a message under 4000 characters." }), {
        status: 400, headers,
      });
    }

    const upstream = await fetch("https://api.openai.com/v1/responses", {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${apiKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        model: "gpt-4.1-mini",
        instructions: "You are GEXORA AI, a helpful accounting and finance assistant. Reply clearly and accurately. You may respond in Tamil or English based on the user's language. Do not claim to access bank accounts, invoices, or live financial records unless the user provides the information.",
        input: message,
        max_output_tokens: 700,
      }),
    });

    const data = await upstream.json();
    if (!upstream.ok) {
      const detail = data?.error?.message || "The AI provider request failed.";
      return new Response(JSON.stringify({ error: detail }), {
        status: upstream.status === 429 ? 429 : 502, headers,
      });
    }

    const reply = (data.output || [])
      .flatMap(item => item.content || [])
      .filter(item => item.type === "output_text")
      .map(item => item.text)
      .join("\n").trim();

    return new Response(JSON.stringify({ reply: reply || "No response was returned." }), {
      status: 200, headers,
    });
  } catch (error) {
    return new Response(JSON.stringify({ error: "Unable to process the request. Please try again." }), {
      status: 500, headers,
    });
  }
};
