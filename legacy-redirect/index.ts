// The site moved from agent-grandma.cdantonio-portfolio.workers.dev to hearth.cdantonio-portfolio.workers.dev.
// This Worker keeps the old name so old links still work: it sends every request to the same path on the new address.
const NEW_ORIGIN = 'https://hearth.cdantonio-portfolio.workers.dev'

export default {
  fetch(req: Request): Response {
    const url = new URL(req.url)
    // 301 tells browsers and search engines the move is permanent
    return Response.redirect(NEW_ORIGIN + url.pathname + url.search, 301)
  },
}
