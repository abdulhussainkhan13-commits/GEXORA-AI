GEXORA AI — Backend-enabled website

WHAT IS INCLUDED
- index.html: responsive GEXORA AI dashboard and AI chat interface
- netlify/functions/chat.mjs: secure server-side OpenAI API proxy
- netlify.toml: Netlify function/build configuration

IMPORTANT SECURITY
- Do not put your OpenAI key in index.html or any browser code.
- In Netlify Site configuration > Environment variables, create:
  Name: OPENAI_API_KEY
  Value: your OpenAI secret key
  Scope must include Functions (or All scopes).
- After changing environment variables, redeploy the site.
- OpenAI API usage may incur charges and requires API billing/credits.

DEPLOY
1. Extract this ZIP.
2. Upload the extracted project folder to your existing Netlify site using a deployment method that runs Netlify's build/function bundling.
3. A static-only file upload that publishes files as-is will NOT deploy the function.
4. After deployment, open the site and use AI Assistant.

NOTE
This is a starter accounting dashboard. The displayed financial figures are sample/demo values. No bank connection, authentication, invoice database, or persistent transaction storage is included.
