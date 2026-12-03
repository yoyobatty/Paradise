import { ReactNode, useEffect } from 'react';
import { Button, Icon } from 'tgui-core/components';
import { classes } from 'tgui-core/react';

import { resolveAsset } from '../assets';
import { useBackend } from '../backend';
import { Layout } from '../layouts';

type RoundState = 'startup' | 'pregame' | 'setting_up' | 'playing' | 'finished';

type Data = {
  name: string;
  job?: string;
  portrait?: string;
  has_tos: boolean;
  has_region?: boolean;
  round_id?: string;
  station: string;
  ready: boolean;
  has_antags: boolean;
  skip_antag: boolean;
  round_state: RoundState;
  time_left?: number;
  delayed?: boolean;
  players?: number;
  players_ready?: number;
  round_time?: number;
  crew?: number;
  alert?: string;
  evac?: string;
  title_screen?: string;
  startup_text?: string;
};

const pad = (num: number) => (num < 10 ? '0' : '') + num;

/** Seconds as m:ss, or h:mm:ss past an hour */
const clock = (secs: number) => {
  const hours = Math.floor(secs / 3600);
  const mins = Math.floor(secs / 60) % 60;
  return (hours ? hours + ':' + pad(mins) : mins) + ':' + pad(secs % 60);
};

const isPreRound = (data: Data) => data.round_state === 'startup' || data.round_state === 'pregame';

const timeLabel = (data: Data) => (isPreRound(data) ? 'Departs' : 'Shift time');

const timeValue = (data: Data) => {
  switch (data.round_state) {
    case 'startup':
      return '--:--';
    case 'pregame':
      return data.delayed ? 'Delayed' : clock(data.time_left || 0);
    case 'setting_up':
      return 'Now';
    default:
      return clock(data.round_time || 0);
  }
};

/** The big word on the ticket stub, and whether it is bad news */
const roundStatus = (data: Data): [string, boolean] => {
  switch (data.round_state) {
    case 'startup':
      return ['Initializing', false];
    case 'pregame':
      return data.delayed ? ['Delayed', true] : ['Boarding', false];
    case 'setting_up':
      return ['Departing', false];
    case 'playing':
      return data.evac ? [data.evac, true] : ['On shift', false];
    default:
      return ['Round over', true];
  }
};

const headcount = (data: Data) => {
  if (isPreRound(data)) {
    let text = data.players + ' in lobby';
    if (data.players_ready !== undefined) {
      text += ' · ' + data.players_ready + ' ready';
    }
    return text;
  }
  return data.crew + ' crew · code ' + data.alert;
};

const stamp = (data: Data): [string, string] | null => {
  if (data.round_state === 'finished') {
    return ['Closed', 'late'];
  }
  if (data.round_state === 'playing') {
    return ['Late boarding', 'late'];
  }
  if (data.ready) {
    return ['Boarding confirmed', 'good'];
  }
  return null;
};

const joinText = (data: Data) => {
  switch (data.round_state) {
    case 'setting_up':
      return 'Starting...';
    case 'finished':
      return 'Round over';
    default:
      return 'Join Game';
  }
};

/** A barcode that stays the same for the same name and round */
const Barcode = (props: { seed: string }) => {
  const seed = props.seed || 'NT';
  const bars: ReactNode[] = [];
  let hash = 7;
  for (let i = 0; i < 44; i++) {
    hash = (hash * 31 + seed.charCodeAt(i % seed.length)) % 997;
    bars.push(
      <span
        key={i}
        className="LobbyMenu__bar"
        style={{ width: 1 + (hash % 3) + 'px', marginRight: 1 + ((hash >> 2) % 2) + 'px' }}
      />
    );
  }
  return <div className="LobbyMenu__barcode">{bars}</div>;
};

const Field = (props: { label: string; value?: string }) => (
  <div className="LobbyMenu__field">
    <div className="LobbyMenu__label">{props.label}</div>
    <div className="LobbyMenu__value">{props.value || '-'}</div>
  </div>
);

const Pass = () => {
  const { data } = useBackend<Data>();
  const [status, bad] = roundStatus(data);
  const passStamp = stamp(data);
  return (
    <div className="LobbyMenu__pass">
      <div className="LobbyMenu__band">
        <img className="LobbyMenu__logo" src={resolveAsset('paradise_logo.png')} />
        <span>Paradise Station</span>
        <span className="LobbyMenu__bandRight">Crew Transfer</span>
      </div>
      <div className="LobbyMenu__body">
        <div className="LobbyMenu__photo">
          {data.portrait ? (
            <img src={'data:image/png;base64,' + data.portrait} />
          ) : (
            <Icon name="question" size={3} color="label" />
          )}
        </div>
        <div className="LobbyMenu__fields">
          <Field label="Passenger" value={data.name} />
          <Field label="Assignment" value={data.job} />
          <Field label="Destination" value={data.station} />
          <div className="LobbyMenu__pair">
            <Field label={timeLabel(data)} value={timeValue(data)} />
            <Field label="Round" value={data.round_id ? '#' + data.round_id : undefined} />
          </div>
        </div>
      </div>
      <div className="LobbyMenu__tear" />
      <div className="LobbyMenu__stub">
        <Barcode seed={data.name + data.round_id} />
        {!!passStamp && (
          <div key={passStamp[0]} className={'LobbyMenu__stamp LobbyMenu__stamp--' + passStamp[1]}>
            {passStamp[0]}
          </div>
        )}
        <div className="LobbyMenu__status">
          <div className={classes(['LobbyMenu__statusBig', bad && 'LobbyMenu__statusBig--bad'])}>{status}</div>
          {headcount(data)}
        </div>
      </div>
    </div>
  );
};

export const LobbyMenu = () => {
  const { act, data } = useBackend<Data>();
  const preRound = isPreRound(data);
  const startup = data.round_state === 'startup';
  const observe = (
    <Button disabled={startup} onClick={() => act('observe')}>
      {startup ? 'Please wait...' : 'Observe'}
    </Button>
  );
  const setup = <Button onClick={() => act('setup')}>Setup Character</Button>;
  // The lobby browser starts at the skin's default size. This stretches it over the map.
  useEffect(() => {
    Byond.winget('paramapwindow.map', 'size').then((size) => {
      Byond.winset(Byond.windowId, { size: typeof size === 'object' ? `${size.x}x${size.y}` : size });
    });
  }, []);
  return (
    // Covers the map and draws the title screen behind the pass
    <Layout
      className="LobbyMenu__screen"
      style={data.title_screen ? { backgroundImage: `url(${data.title_screen})` } : undefined}
    >
      {!!data.startup_text && (
        <div className="LobbyMenu__startup" dangerouslySetInnerHTML={{ __html: data.startup_text }} />
      )}
      <div className="LobbyMenu">
        <Pass />
        {preRound ? (
          <>
            {data.ready ? (
              <div className="LobbyMenu__row">
                <div className="LobbyMenu__big LobbyMenu__readyTag">
                  <Icon name="check" mr={1} />
                  Ready
                </div>
                <Button className="LobbyMenu__cancel" color="average" onClick={() => act('unready')}>
                  Cancel
                </Button>
              </div>
            ) : (
              <div className="LobbyMenu__row">
                <Button className="LobbyMenu__big" color="good" onClick={() => act('ready')}>
                  Declare Ready
                </Button>
              </div>
            )}
            <div className="LobbyMenu__row">
              {setup}
              {observe}
            </div>
          </>
        ) : (
          <>
            <div className="LobbyMenu__row">
              <Button
                className="LobbyMenu__big"
                color="good"
                disabled={data.round_state !== 'playing'}
                onClick={() => act('join')}
              >
                {joinText(data)}
              </Button>
            </div>
            <div className="LobbyMenu__row">
              <Button onClick={() => act('manifest')}>Crew Manifest</Button>
              {observe}
              {setup}
            </div>
          </>
        )}
        <div className="LobbyMenu__row LobbyMenu__small">
          {!!data.has_antags && (
            <Button
              icon={data.skip_antag ? 'square' : 'square-check'}
              tooltip={'You are ' + (data.skip_antag ? 'ineligible' : 'eligible') + ' for all antag roles.'}
              onClick={() => act('skip_antag')}
            >
              Antag roles
            </Button>
          )}
          {!!data.has_tos && <Button onClick={() => act('tos')}>Terms of Service</Button>}
          {!!data.has_region && <Button onClick={() => act('region')}>Region</Button>}
        </div>
      </div>
    </Layout>
  );
};
