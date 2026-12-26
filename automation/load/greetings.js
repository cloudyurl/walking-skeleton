import { check } from 'k6'
import http from 'k6/http'

// Stays under the ingress limit of 20 requests a second per client.
export const options = {
  scenarios: { steady: { executor: 'constant-arrival-rate', rate: 10, timeUnit: '1s', duration: '30s', preAllocatedVUs: 10 } },
  thresholds: { http_req_failed: ['rate<0.01'], http_req_duration: ['p(95)<500'] },
}

export default function () {
  check(http.get(`${__ENV.BASE_URL}/api/greetings`), { 'status is 200': (r) => r.status === 200 })
}
