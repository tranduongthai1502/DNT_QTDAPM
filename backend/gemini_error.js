'use strict';

function classifyGeminiError(httpStatus, payload) {
  const error = payload && typeof payload === 'object' ? payload.error : null;
  const code = typeof error?.status === 'string' ? error.status : null;
  const reasons = Array.isArray(error?.details)
    ? error.details.map((detail) => detail?.reason).filter((reason) => typeof reason === 'string')
    : [];
  const reason = reasons[0] || null;
  const diagnostic = {providerStatus: httpStatus, providerCode: code, providerReason: reason};

  if (reason === 'API_KEY_INVALID') {
    return {status: 503, message: 'Khóa Gemini API không hợp lệ. Hãy kiểm tra GEMINI_API_KEY trên Vercel.', diagnostic};
  }
  if (httpStatus === 401 || httpStatus === 403) {
    return {status: 503, message: 'Khóa Gemini API chưa có quyền dùng dịch vụ nhận diện ảnh. Hãy kiểm tra API key và quyền truy cập trong Google AI Studio.', diagnostic};
  }
  if (httpStatus === 404) {
    return {
      status: 503,
      message: code === 'NOT_FOUND'
        ? 'Model Gemini hiện không khả dụng cho API key này. Hãy kiểm tra GEMINI_MODEL trên Vercel.'
        : 'Gemini trả lỗi 404 không có thông tin chi tiết. Vui lòng thử lại sau.',
      diagnostic,
    };
  }
  if (httpStatus === 429) {
    return {status: 503, message: 'Gemini đã hết hạn mức hoặc quá nhiều yêu cầu. Hãy kiểm tra Rate limits trong Google AI Studio.', diagnostic};
  }
  if (httpStatus === 400) {
    return {status: 503, message: 'Gemini từ chối yêu cầu phân tích ảnh. Hãy kiểm tra cấu hình API và định dạng ảnh.', diagnostic};
  }
  return {status: 503, message: 'Dịch vụ nhận diện ảnh đang bận. Vui lòng thử lại sau.', diagnostic};
}

module.exports = {classifyGeminiError};
