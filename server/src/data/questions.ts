/** A single multiple-choice question. `answer` is the 0-based index into options. */
export interface Question {
  id: string;
  category: string;
  q: string;
  options: [string, string, string, string];
  answer: 0 | 1 | 2 | 3;
}

/** Persian general-knowledge question bank. */
export const QUESTIONS: Question[] = [
  { id: "q01", category: "عمومی", q: "پایتخت ایران کدام شهر است؟", options: ["تهران", "اصفهان", "شیراز", "تبریز"], answer: 0 },
  { id: "q02", category: "علمی", q: "بزرگ‌ترین سیاره منظومه شمسی کدام است؟", options: ["زمین", "مشتری", "زحل", "مریخ"], answer: 1 },
  { id: "q03", category: "علمی", q: "نماد شیمیایی O مربوط به کدام عنصر است؟", options: ["طلا", "اکسیژن", "آهن", "نقره"], answer: 1 },
  { id: "q04", category: "ادبیات", q: "سراینده شاهنامه کیست؟", options: ["حافظ", "فردوسی", "سعدی", "مولوی"], answer: 1 },
  { id: "q05", category: "جغرافیا", q: "جهان چند قاره دارد؟", options: ["۵", "۶", "۷", "۸"], answer: 2 },
  { id: "q06", category: "علمی", q: "بزرگ‌ترین پستاندار جهان کدام است؟", options: ["فیل", "نهنگ آبی", "زرافه", "کرگدن"], answer: 1 },
  { id: "q07", category: "علمی", q: "آب در چند درجه سانتی‌گراد می‌جوشد؟", options: ["۹۰", "۱۰۰", "۸۰", "۱۲۰"], answer: 1 },
  { id: "q08", category: "جغرافیا", q: "بلندترین کوه جهان کدام است؟", options: ["اورست", "دماوند", "کی‌۲", "آلپ"], answer: 0 },
  { id: "q09", category: "عمومی", q: "واحد پول ژاپن چیست؟", options: ["یوان", "ین", "وون", "دلار"], answer: 1 },
  { id: "q10", category: "علمی", q: "کدام سیاره به «سیاره سرخ» معروف است؟", options: ["زهره", "مریخ", "عطارد", "مشتری"], answer: 1 },
  { id: "q11", category: "تاریخ", q: "مخترع لامپ روشنایی کیست؟", options: ["ادیسون", "نیوتن", "اینشتین", "تسلا"], answer: 0 },
  { id: "q12", category: "ورزش", q: "هر تیم فوتبال چند بازیکن در زمین دارد؟", options: ["۹", "۱۰", "۱۱", "۱۲"], answer: 2 },
  { id: "q13", category: "جغرافیا", q: "پایتخت فرانسه کدام شهر است؟", options: ["لندن", "پاریس", "رم", "مادرید"], answer: 1 },
  { id: "q14", category: "جغرافیا", q: "بزرگ‌ترین اقیانوس جهان کدام است؟", options: ["اطلس", "آرام", "هند", "منجمد شمالی"], answer: 1 },
  { id: "q15", category: "ادبیات", q: "نویسنده رمان «بوف کور» کیست؟", options: ["صادق هدایت", "جلال آل‌احمد", "نیما یوشیج", "احمد شاملو"], answer: 0 },
  { id: "q16", category: "علمی", q: "سریع‌ترین حیوان خشکی کدام است؟", options: ["یوزپلنگ", "شیر", "اسب", "آهو"], answer: 0 },
  { id: "q17", category: "جغرافیا", q: "کدام کشور بیشترین جمعیت جهان را دارد؟", options: ["هند", "چین", "آمریکا", "اندونزی"], answer: 0 },
  { id: "q18", category: "علمی", q: "نماد شیمیایی آب چیست؟", options: ["CO2", "H2O", "O2", "NaCl"], answer: 1 },
  { id: "q19", category: "عمومی", q: "در رنگین‌کمان چند رنگ دیده می‌شود؟", options: ["۵", "۶", "۷", "۸"], answer: 2 },
  { id: "q20", category: "جغرافیا", q: "پایتخت ژاپن کدام شهر است؟", options: ["توکیو", "پکن", "سئول", "بانکوک"], answer: 0 },
  { id: "q21", category: "جغرافیا", q: "بزرگ‌ترین کشور جهان از نظر مساحت کدام است؟", options: ["کانادا", "روسیه", "چین", "آمریکا"], answer: 1 },
  { id: "q22", category: "علمی", q: "قلب انسان چند حفره دارد؟", options: ["۲", "۳", "۴", "۵"], answer: 2 },
  { id: "q23", category: "تاریخ", q: "مخترع تلفن کیست؟", options: ["گراهام بل", "ادیسون", "مارکونی", "فاراده"], answer: 0 },
  { id: "q24", category: "علمی", q: "کدام سیاره به داشتن حلقه‌های زیبا معروف است؟", options: ["زحل", "مریخ", "زهره", "عطارد"], answer: 0 },
  { id: "q25", category: "جغرافیا", q: "پایتخت آلمان کدام شهر است؟", options: ["مونیخ", "برلین", "هامبورگ", "فرانکفورت"], answer: 1 },
  { id: "q26", category: "علمی", q: "کدام فلز در دمای اتاق مایع است؟", options: ["جیوه", "آهن", "طلا", "مس"], answer: 0 },
  { id: "q27", category: "جغرافیا", q: "بزرگ‌ترین صحرای گرم جهان کدام است؟", options: ["گبی", "صحرای بزرگ آفریقا", "کالاهاری", "آتاکاما"], answer: 1 },
  { id: "q28", category: "عمومی", q: "ایران چند استان دارد؟", options: ["۲۹", "۳۱", "۳۳", "۳۰"], answer: 1 },
  { id: "q29", category: "علمی", q: "نور خورشید تقریباً چند دقیقه طول می‌کشد تا به زمین برسد؟", options: ["حدود ۸ دقیقه", "۲ دقیقه", "۲۰ دقیقه", "۱ ساعت"], answer: 0 },
  { id: "q30", category: "عمومی", q: "کدام زبان بیشترین گویشور بومی را در جهان دارد؟", options: ["انگلیسی", "چینی ماندارین", "اسپانیایی", "هندی"], answer: 1 },
];

/** Fisher–Yates shuffle (returns a new array). */
function shuffle<T>(arr: T[]): T[] {
  const a = arr.slice();
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}

/** Pick `n` unique random questions for a match. */
export function pickRounds(n: number): Question[] {
  return shuffle(QUESTIONS).slice(0, Math.min(n, QUESTIONS.length));
}
