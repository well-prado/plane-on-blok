/** The file of a multipart form, or of a JSON body that carries it as text. */
export function sent(body: any) {
  const part = body?.asset || body?.file || body?.attachment;
  const file = typeof part?.base64 === "string" ? part : null;
  return {
    filename: String((file ? file.filename : body?.name || body?.filename) || "upload.bin").replace(/[^a-zA-Z0-9._-]/g, "_"),
    contentType: String((file ? file.contentType : body?.type || body?.content_type) || "application/octet-stream"),
    isFile: file !== null,
    bytes: file ? Buffer.from(file.base64, "base64") : Buffer.from(String(body?.content || ""), "utf8"),
  };
}
