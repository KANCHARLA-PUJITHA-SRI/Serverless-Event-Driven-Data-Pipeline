
import useMetrics, { API_URL, REFRESH_MS } from "./useMetrics";

function MetricCard({ title, value, subtitle, icon, color }) {
  return (
    <div className={`metric-card ${color}`}>
      <div className="metric-top">
        <span>{title}</span>
        <span className="metric-icon">{icon}</span>
      </div>
      <div className="metric-value">{value}</div>
      <div className="metric-subtitle">{subtitle}</div>
    </div>
  );
}

function PipelineNode({ title, subtitle, icon, color }) {
  return (
    <div className="pipeline-node">
      <div className={`node-icon ${color}`}>{icon}</div>
      <div className="node-title">{title}</div>
      <div className="node-subtitle">{subtitle}</div>
    </div>
  );
}

function SetupNotice({ error }) {
  return (
    <main className="dashboard">
      <h1>Serverless Pipeline Monitor</h1>
      {!API_URL ? (
        <p className="notice">
          Set VITE_API_URL in frontend/.env and restart the development server.
        </p>
      ) : error ? (
        <p className="notice bad">
          Could not reach {API_URL}/metrics: {error}
        </p>
      ) : (
        <p className="notice">Loading dashboard metrics...</p>
      )}
    </main>
  );
}

export default function Dashboard() {
  const { data, error } = useMetrics();

  if (!data) return <SetupNotice error={error} />;

  const maxType = Math.max(1, ...data.byType.map(t => t.count));
  const stale = Boolean(error);

  const processedShare = data.received > 0
    ? Math.min(100, (data.processed / data.received) * 100)
    : 0;

  return (
    <main className="dashboard">

      {/* HEADER */}
      <header className="dashboard-header">
        <div>
          <div className="eyebrow">CLOUD OPERATIONS CENTER</div>
          <h1>Serverless Pipeline Monitor</h1>
          <p>Real-time event processing and failure recovery analytics</p>
        </div>

        <div className="header-status">
          <span className={`status-dot ${stale ? "offline" : ""}`}></span>
          <div>
            <strong>{stale ? "Updates failing" : "Monitoring Active"}</strong>
            <small>
              {stale
                ? "Showing last good data"
                : `Auto refresh: ${Math.round(REFRESH_MS / 1000)} seconds`}
            </small>
          </div>
        </div>
      </header>

      {/* METRICS */}
      <section className="metrics-section">
        <div className="section-heading">
          <div>
            <span className="eyebrow">SYSTEM OVERVIEW</span>
            <h2>Pipeline Performance</h2>
          </div>
          <span className="update-time">
            Last updated: {new Date(data.generatedAt).toLocaleTimeString()}
          </span>
        </div>

        <div className="metrics-grid">
          <MetricCard
            title="Total Received"
            value={data.received}
            subtitle="Events received"
            icon="⇣"
            color="blue"
          />

          <MetricCard
            title="Successfully Processed"
            value={data.processed}
            subtitle="Saved to MySQL"
            icon="✓"
            color="green"
          />

          <MetricCard
            title="Queue Depth"
            value={data.queueDepth}
            subtitle={`${data.inFlight} currently processing`}
            icon="≋"
            color="purple"
          />

          <MetricCard
            title="Dead Letter Queue"
            value={data.dlqCount}
            subtitle="Failed messages retained"
            icon="!"
            color="red"
          />
        </div>
      </section>

      {/* ARCHITECTURE */}
      <section className="panel architecture-panel">
        <div className="section-heading">
          <div>
            <span className="eyebrow">PROCESSING ARCHITECTURE</span>
            <h2>Event Processing Pipeline</h2>
            <p>End-to-end serverless event flow</p>
          </div>
          <span className="architecture-label">AWS ARCHITECTURE</span>
        </div>

        <div className="architecture-flow">
          <PipelineNode
            title="API Gateway"
            subtitle="Event Ingestion"
            icon="⇥"
            color="blue"
          />

          <span className="flow-arrow">→</span>

          <PipelineNode
            title="Amazon SQS"
            subtitle="Message Queue"
            icon="≋"
            color="purple"
          />

          <span className="flow-arrow">→</span>

          <PipelineNode
            title="AWS Lambda"
            subtitle="Processing"
            icon="λ"
            color="orange"
          />

          <span className="flow-arrow">→</span>

          <PipelineNode
            title="Amazon RDS"
            subtitle="MySQL Database"
            icon="▤"
            color="green"
          />
        </div>

        <div className="architecture-bottom">
          <div className="architecture-info">
            <span className="mini-dot red-dot"></span>
            <div>
              <strong>Dead Letter Queue</strong>
              <small>Failed messages retained for recovery</small>
            </div>
            <b>{data.dlqCount}</b>
          </div>

          <div className="architecture-info">
            <span className="mini-dot purple-dot"></span>
            <div>
              <strong>Amazon CloudWatch</strong>
              <small>Logs and monitoring</small>
            </div>
          </div>
        </div>
      </section>

      {/* ANALYTICS */}
      <div className="analytics-grid">

        <section className="panel">
          <div className="section-heading">
            <div>
              <span className="eyebrow">EVENT ANALYTICS</span>
              <h2>Events by Type</h2>
              <p>Distribution of saved events</p>
            </div>
          </div>

          {data.byType.length === 0 ? (
            <p className="empty">No events available yet.</p>
          ) : (
            <div className="chart-area">
              {data.byType.map(t => (
                <div className="chart-row" key={t.type}>
                  <div className="chart-label">{t.type}</div>
                  <div className="chart-track">
                    <div
                      className="chart-bar"
                      style={{
                        width: `${(t.count / maxType) * 100}%`
                      }}
                    />
                  </div>
                  <strong>{t.count}</strong>
                </div>
              ))}
            </div>
          )}
        </section>

        <section className="panel performance-panel">
          <div>
            <span className="eyebrow">PROCESSING METRICS</span>
            <h2>Performance Summary</h2>
            <p>Current pipeline statistics</p>
          </div>

          <div className="performance-item">
            <div className="performance-heading">
              <span>Processed share of received events</span>
              <strong>{processedShare.toFixed(1)}%</strong>
            </div>
            <div className="performance-track">
              <div
                className="performance-fill"
                style={{ width: `${processedShare}%` }}
              />
            </div>
          </div>

          <div className="performance-stat">
            <span>Average Processing Time</span>
            <strong>{data.avgProcessingMs} ms</strong>
          </div>

          <div className="performance-stat">
            <span>Currently In Flight</span>
            <strong>{data.inFlight}</strong>
          </div>

          <div className="performance-stat">
            <span>Waiting in Queue</span>
            <strong>{data.queueDepth}</strong>
          </div>

          <div className="performance-stat">
            <span>Failed Messages (DLQ)</span>
            <strong className="red-text">{data.dlqCount}</strong>
          </div>
        </section>
      </div>

      {/* RECENT EVENTS */}
      <section className="panel recent-panel">
        <div className="section-heading">
          <div>
            <span className="eyebrow">EVENT ACTIVITY</span>
            <h2>Recent Processed Events</h2>
            <p>Latest 10 events recorded by the pipeline</p>
          </div>
          <span className="table-count">
            {data.recent.length} records
          </span>
        </div>

        {data.recent.length === 0 ? (
          <p className="empty">No events recorded yet. Send an event through Postman.</p>
        ) : (
          <div className="table-wrapper">
            <table>
              <thead>
                <tr>
                  <th>Event ID</th>
                  <th>Event Type</th>
                  <th>User ID</th>
                  <th className="num">Amount</th>
                  <th>Timestamp</th>
                  <th>Status</th>
                  <th className="num">Duration</th>
                </tr>
              </thead>
              <tbody>
                {data.recent.map(e => (
                  <tr key={e.eventId}>
                    <td className="event-id">{e.eventId}</td>
                    <td>{e.eventType}</td>
                    <td>{e.userId}</td>
                    <td className="num">{e.amount}</td>
                    <td>{e.timestamp}</td>
                    <td>
                      <span className={`event-status ${String(e.status).toLowerCase()}`}>
                        {e.status}
                      </span>
                    </td>
                    <td className="num">{e.processingMs} ms</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>

      {/* FOOTER */}
      <footer className="dashboard-footer">
        <span>Intelligent Serverless Event-Driven Data Pipeline</span>
        <span>Real-time Monitoring · Failure Recovery · Analytics</span>
      </footer>

    </main>
  );
}
