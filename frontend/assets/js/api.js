// Use a relative URL so the project works even if its folder name changes.
const API_URL = new URL('../backend/api/index.php', window.location.href);
const API = {
  csrf: null,
  endpoint(path) {
    const url = new URL(API_URL.href);
    const [route, query] = path.split('?');
    url.searchParams.set('route', route);
    if (query) new URLSearchParams(query).forEach((value, key) => url.searchParams.set(key, value));
    return url.href;
  },
  async readResponse(response) {
    const raw = await response.text();
    let result;
    try { result = JSON.parse(raw); }
    catch {
      const detail = raw.trim().replace(/<[^>]*>/g, ' ').replace(/\s+/g, ' ').slice(0, 220);
      throw new Error(detail || `Server returned HTTP ${response.status}. Check the PHP error log.`);
    }
    if (!response.ok || !result.success) {
      const message = result.errors ? Object.values(result.errors).join(' ') : result.message;
      throw new Error(message || `Request failed (HTTP ${response.status}).`);
    }
    return result.data;
  },
  async request(path, options = {}) {
    const headers = {'Content-Type':'application/json', ...(options.headers || {})};
    if (options.method && options.method !== 'GET') {
      if (!this.csrf) await this.getCsrf();
      headers['X-CSRF-Token'] = this.csrf;
    }
    const response = await fetch(this.endpoint(path), {
      ...options, headers, credentials:'same-origin'
    });
    return this.readResponse(response);
  },
  async getCsrf() {
    const response = await fetch(this.endpoint('csrf'), {credentials:'same-origin'});
    const data = await this.readResponse(response);
    this.csrf = data.csrf;
    return this.csrf;
  },
  get(path) { return this.request(path); },
  post(path, data) { return this.request(path,{method:'POST',body:JSON.stringify(data)}); },
  put(path, data) { return this.request(path,{method:'PUT',body:JSON.stringify(data)}); }
};
