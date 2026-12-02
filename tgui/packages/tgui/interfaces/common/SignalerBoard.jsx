import { useEffect, useRef, useState } from 'react';
import { Box, Button, Dropdown, Icon, NumberInput, Section, Stack } from 'tgui-core/components';

// A programmable signaler's board: chips with pulse pins down their sides, wires drawn between them.
const NODE_W = 172;
const HEAD_H = 22;
const ROW_H = 18;
const DOT = 10;
// Room for one chip and the gap under it when new chips are placed
const SLOT_H = 115;
const PULSE = '#ee933f';
const CATEGORIES = ['Trigger', 'Logic', 'Output'];
const HEAD_COLORS = { Trigger: '#2f5a3a', Logic: '#2e4560', Output: '#6a4422' };

const wireLabel = (wire) => wire.color_name + (wire.cut ? ' (cut)' : '');
const clamp = (value, low, high) => Math.min(Math.max(value, low), high);

// Where a pin's dot sits on the board (the chip has a 1px border)
const pinPoint = (pos, side, index) => ({
  x: side === 'out' ? pos.x + NODE_W - 1 : pos.x + 1,
  y: pos.y + 1 + HEAD_H + index * ROW_H + ROW_H / 2,
});

const curve = (a, b) => {
  const bend = Math.max(40, Math.abs(b.x - a.x) / 2);
  return `M ${a.x} ${a.y} C ${a.x + bend} ${a.y}, ${b.x - bend} ${b.y}, ${b.x} ${b.y}`;
};

const linkKey = (link) => `${link.from}:${link.out}>${link.to}:${link.in}`;

export const SignalerBoard = ({ act, board, wires }) => {
  const { armed, chips = [], links = [], catalog = [], checks = [], board_width, board_height } = board;
  const types = {};
  catalog.forEach((entry) => {
    types[entry.type] = entry;
  });
  const outputs = wires.filter((wire) => wire.program_output);
  const boardRef = useRef(null);
  const dragRef = useRef(null);
  const [drag, setDrag] = useState(null);
  const [moved, setMoved] = useState({});
  const [pending, setPending] = useState(null);
  const [mouse, setMouse] = useState(null);

  const boardPoint = (event) => {
    const rect = boardRef.current.getBoundingClientRect();
    return { x: event.clientX - rect.left, y: event.clientY - rect.top };
  };
  const posOf = (chip) => {
    if (drag && drag.id === chip.id) {
      return drag;
    }
    return moved[chip.id] || chip;
  };
  const updateDrag = (value) => {
    dragRef.current = value;
    setDrag(value);
  };

  // Forget a moved chip's local spot once the server sends the same spot back
  useEffect(() => {
    const stale = Object.keys(moved).filter((id) => {
      const chip = chips.find((other) => String(other.id) === id);
      return !chip || (chip.x === moved[id].x && chip.y === moved[id].y);
    });
    if (stale.length) {
      const next = { ...moved };
      stale.forEach((id) => delete next[id]);
      setMoved(next);
    }
  }, [chips]);

  // While a chip is dragged, follow the mouse anywhere in the window
  const dragging = drag ? drag.id : null;
  useEffect(() => {
    if (dragging === null) {
      return;
    }
    const onMove = (event) => {
      const current = dragRef.current;
      const point = boardPoint(event);
      updateDrag({
        ...current,
        x: clamp(Math.round(point.x - current.dx), 0, board_width - NODE_W),
        y: clamp(Math.round(point.y - current.dy), 0, board_height - HEAD_H),
      });
    };
    const onUp = () => {
      const current = dragRef.current;
      if (current.x !== current.startX || current.y !== current.startY) {
        act('chip_move', { id: current.id, x: current.x, y: current.y });
        setMoved((previous) => ({ ...previous, [current.id]: { x: current.x, y: current.y } }));
      }
      updateDrag(null);
    };
    document.addEventListener('mousemove', onMove);
    document.addEventListener('mouseup', onUp);
    return () => {
      document.removeEventListener('mousemove', onMove);
      document.removeEventListener('mouseup', onUp);
    };
  }, [dragging]);

  const startDrag = (event, chip) => {
    if (event.button !== 0) {
      return;
    }
    event.preventDefault();
    event.stopPropagation();
    const point = boardPoint(event);
    const pos = posOf(chip);
    updateDrag({
      id: chip.id,
      dx: point.x - pos.x,
      dy: point.y - pos.y,
      x: pos.x,
      y: pos.y,
      startX: pos.x,
      startY: pos.y,
    });
  };

  const clickPin = (event, chip, pin, side) => {
    event.stopPropagation();
    if (armed) {
      return;
    }
    if (pending && pending.side !== side) {
      const from = side === 'out' ? { id: chip.id, pin } : pending;
      const to = side === 'in' ? { id: chip.id, pin } : pending;
      act('link_add', { from: from.id, out: from.pin, to: to.id, in: to.pin });
      setPending(null);
      return;
    }
    setPending({ id: chip.id, pin, side });
    setMouse(null);
  };

  // A new chip goes in the first free spot of a roomy grid, row by row
  const addChip = (type) => {
    const columns = Math.max(2, Math.floor((board_width - 10) / (NODE_W + 40)));
    const columnGap = (board_width - 20 - NODE_W) / (columns - 1);
    const rows = Math.max(1, Math.floor((board_height - 100) / SLOT_H) + 1);
    const spots = [];
    for (let row = 0; row < rows; row++) {
      for (let column = 0; column < columns; column++) {
        spots.push({ x: Math.round(10 + column * columnGap), y: 10 + row * SLOT_H });
      }
    }
    const taken = (spot) =>
      chips.some((chip) => {
        const pos = posOf(chip);
        return Math.abs(pos.x - spot.x) < NODE_W && Math.abs(pos.y - spot.y) < SLOT_H - 10;
      });
    const spot = spots.find((free) => !taken(free)) || spots[chips.length % spots.length];
    act('chip_add', { type, x: spot.x, y: spot.y });
  };

  const chipById = {};
  chips.forEach((chip) => {
    chipById[chip.id] = chip;
  });
  const linkedPins = {};
  links.forEach((link) => {
    linkedPins[`${link.from}:out:${link.out}`] = true;
    linkedPins[`${link.to}:in:${link.in}`] = true;
  });

  const linkEnds = (link) => {
    const from = chipById[link.from];
    const to = chipById[link.to];
    const fromType = from && types[from.type];
    const toType = to && types[to.type];
    if (!fromType || !toType) {
      return null;
    }
    return [
      pinPoint(posOf(from), 'out', fromType.outputs.indexOf(link.out)),
      pinPoint(posOf(to), 'in', toType.inputs.indexOf(link.in)),
    ];
  };

  let preview = null;
  if (pending && mouse && chipById[pending.id] && types[chipById[pending.id].type]) {
    const entry = types[chipById[pending.id].type];
    const pins = pending.side === 'out' ? entry.outputs : entry.inputs;
    const start = pinPoint(posOf(chipById[pending.id]), pending.side, pins.indexOf(pending.pin));
    preview = pending.side === 'out' ? curve(start, mouse) : curve(mouse, start);
  }

  const frequencyInput = (value, onChange) => (
    <NumberInput
      width="52px"
      step={0.2}
      minValue={board.min_frequency / 10}
      maxValue={board.max_frequency / 10}
      value={value / 10}
      format={(frequency) => frequency.toFixed(1)}
      disabled={armed}
      onChange={(frequency) => onChange(Math.round(frequency * 10))}
    />
  );
  const codeInput = (value, onChange) => (
    <NumberInput width="34px" step={1} minValue={1} maxValue={100} value={value} disabled={armed} onChange={onChange} />
  );

  const chipSettings = (chip) => {
    const set = (key, value) => act('chip_set', { id: chip.id, key, value });
    switch (chip.type) {
      case 'sensor':
        return (
          <>
            <Box color="label" mb={0.5}>
              {board.input ? board.input : 'Socket is empty'}
            </Box>
            <Button
              compact
              content={board.input ? 'Unplug' : 'Plug in held'}
              tooltip={board.input ? null : 'Plugs in the proximity sensor or timer in your hand'}
              disabled={armed}
              onClick={() => act('program_input')}
            />
            {!!board.input && (
              <Button
                compact
                selected={board.input_active}
                content={board.input_active ? 'On' : 'Off'}
                disabled={armed}
                onClick={() => act('program_sensor_toggle')}
              />
            )}
          </>
        );
      case 'radio_in':
      case 'radio_out':
        return (
          <>
            {frequencyInput(chip.frequency, (value) => set('frequency', value))}
            {' / '}
            {codeInput(chip.code, (value) => set('code', value))}
          </>
        );
      case 'button':
        return (
          <Button
            compact
            content="Press"
            disabled={!armed}
            tooltip={armed ? null : 'Arm the board first'}
            onClick={() => act('program_press', { id: chip.id })}
          />
        );
      case 'delay':
        return (
          <>
            <NumberInput
              width="60px"
              step={0.1}
              minValue={0.1}
              maxValue={30}
              value={chip.delay / 10}
              format={(value) => `${value.toFixed(1)} s`}
              disabled={armed}
              onChange={(value) => set('delay', Math.round(value * 10))}
            />
            {!!chip.waiting && <Box inline ml={1} color="average">{`${chip.waiting} waiting`}</Box>}
          </>
        );
      case 'toggle':
        return <Box color="label">Next: {chip.next}</Box>;
      case 'counter':
        return (
          <>
            Every{' '}
            <NumberInput
              width="38px"
              step={1}
              minValue={2}
              maxValue={20}
              value={chip.count}
              disabled={armed}
              onChange={(value) => set('count', value)}
            />
            <Box inline ml={1} color="label">{`${chip.seen}/${chip.count}`}</Box>
          </>
        );
      case 'random':
        return <Box color="label">Half and half</Box>;
      case 'gate':
        return (
          <>
            <Button.Checkbox
              compact
              checked={chip.starts_open}
              content="Starts open"
              disabled={armed}
              onClick={() => set('starts_open', chip.starts_open ? 0 : 1)}
            />
            <Box inline ml={1} color={chip.open ? 'good' : 'bad'}>
              {chip.open ? 'Open' : 'Closed'}
            </Box>
          </>
        );
      case 'check':
        if (!checks.length) {
          return <Box color="bad">Nothing to read here</Box>;
        }
        return (
          <Dropdown
            width="160px"
            options={checks}
            selected={chip.check}
            displayText={chip.check || 'Pick a reading'}
            disabled={armed}
            onSelected={(value) => set('check', value)}
          />
        );
      case 'pulse_wire': {
        if (!outputs.length) {
          return <Box color="bad">Clip a wire first</Box>;
        }
        const clipped = outputs.find((wire) => wire.color === chip.color);
        return (
          <Dropdown
            width="160px"
            options={outputs.map((wire) => ({ value: wire.color, displayText: wireLabel(wire) }))}
            selected={chip.color}
            displayText={clipped ? wireLabel(clipped) : 'Pick a clipped wire'}
            disabled={armed}
            onSelected={(value) => set('color', value)}
          />
        );
      }
      default:
        return null;
    }
  };

  const pinDot = (chip, pin, side) => {
    const key = `${chip.id}:${side}:${pin}`;
    const chosen = pending && pending.id === chip.id && pending.pin === pin && pending.side === side;
    return (
      <Box
        onMouseDown={(event) => event.stopPropagation()}
        onClick={(event) => clickPin(event, chip, pin, side)}
        style={{
          position: 'absolute',
          top: `${(ROW_H - DOT) / 2}px`,
          [side === 'out' ? 'right' : 'left']: `${-DOT / 2}px`,
          width: `${DOT}px`,
          height: `${DOT}px`,
          borderRadius: '50%',
          border: `2px solid ${PULSE}`,
          background: chosen ? '#ffffff' : linkedPins[key] ? PULSE : '#1d2621',
          cursor: armed ? 'default' : 'crosshair',
          zIndex: 2,
        }}
      />
    );
  };

  const renderChip = (chip) => {
    const entry = types[chip.type];
    if (!entry) {
      return null;
    }
    const pos = posOf(chip);
    const rows = Math.max(entry.inputs.length, entry.outputs.length);
    return (
      <Box
        key={chip.id}
        style={{
          position: 'absolute',
          left: `${pos.x}px`,
          top: `${pos.y}px`,
          width: `${NODE_W}px`,
          background: '#1d2621',
          border: '1px solid #536a56',
          borderRadius: '3px',
          boxShadow: '0 2px 6px rgba(0, 0, 0, 0.5)',
          zIndex: drag && drag.id === chip.id ? 3 : 1,
        }}
      >
        <Box
          onMouseDown={(event) => startDrag(event, chip)}
          title={entry.desc}
          style={{
            display: 'flex',
            height: `${HEAD_H}px`,
            lineHeight: `${HEAD_H}px`,
            padding: '0 5px',
            background: HEAD_COLORS[entry.category],
            cursor: 'move',
            userSelect: 'none',
          }}
        >
          <Box bold style={{ flexGrow: 1, overflow: 'hidden', whiteSpace: 'nowrap' }}>
            {entry.name}
          </Box>
          {!armed && (
            <Icon
              name="times"
              style={{ cursor: 'pointer', lineHeight: `${HEAD_H}px` }}
              onMouseDown={(event) => event.stopPropagation()}
              onClick={() => act('chip_remove', { id: chip.id })}
            />
          )}
        </Box>
        {Array.from({ length: rows }, (_, index) => (
          <Box
            key={index}
            style={{ position: 'relative', height: `${ROW_H}px`, lineHeight: `${ROW_H}px`, fontSize: '11px' }}
          >
            {!!entry.inputs[index] && (
              <>
                {pinDot(chip, entry.inputs[index], 'in')}
                <Box style={{ position: 'absolute', left: '9px' }}>{entry.inputs[index]}</Box>
              </>
            )}
            {!!entry.outputs[index] && (
              <>
                <Box style={{ position: 'absolute', right: '9px' }}>{entry.outputs[index]}</Box>
                {pinDot(chip, entry.outputs[index], 'out')}
              </>
            )}
          </Box>
        ))}
        <Box style={{ padding: '3px 5px', fontSize: '11px', borderTop: '1px solid rgba(255, 255, 255, 0.08)' }}>
          {chipSettings(chip)}
        </Box>
      </Box>
    );
  };

  let hint = 'Drag a chip by its title. Click an output dot, then an input dot, to wire. Click a wire to cut it.';
  if (armed) {
    hint = 'Disarm to edit. Chips can still be moved.';
  } else if (pending) {
    hint = `Click an ${pending.side === 'out' ? 'input dot (left)' : 'output dot (right)'} to finish, or the board to cancel.`;
  }
  const canAdd = (entry) =>
    !armed &&
    chips.length < board.max_chips &&
    !(entry.max > 0 && chips.filter((chip) => chip.type === entry.type).length >= entry.max);

  return (
    <Section
      fill
      title="Programmable Signaler"
      buttons={
        <>
          <Box inline color="label" mr={1}>{`${chips.length}/${board.max_chips} chips`}</Box>
          <Button selected={armed} content={armed ? 'Disarm' : 'Arm'} onClick={() => act('program_arm')} />
          <Button content="Unmount" onClick={() => act('unmount_programmer')} />
        </>
      }
    >
      <Stack vertical fill>
        <Stack.Item>
          <Box style={{ display: 'flex', flexWrap: 'wrap', alignItems: 'center', rowGap: '2px' }}>
            {CATEGORIES.map((category) => (
              <Box key={category} style={{ display: 'flex', alignItems: 'center', marginRight: '10px' }}>
                <Box
                  title={category}
                  style={{
                    width: '4px',
                    height: '18px',
                    marginRight: '3px',
                    borderRadius: '2px',
                    background: HEAD_COLORS[category],
                  }}
                />
                {catalog
                  .filter((entry) => entry.category === category)
                  .map((entry) => (
                    <Button
                      key={entry.type}
                      compact
                      content={entry.name}
                      tooltip={`Add a ${entry.name} chip: ${entry.desc}`}
                      disabled={!canAdd(entry)}
                      onClick={() => addChip(entry.type)}
                    />
                  ))}
              </Box>
            ))}
          </Box>
        </Stack.Item>
        <Stack.Item grow basis={0} style={{ position: 'relative' }}>
          <Box
            style={{
              position: 'absolute',
              top: 0,
              bottom: 0,
              left: 0,
              right: 0,
              overflow: 'auto',
              border: '1px solid rgba(255, 255, 255, 0.1)',
            }}
          >
            <div
              ref={boardRef}
              onMouseDown={() => setPending(null)}
              onMouseMove={pending ? (event) => setMouse(boardPoint(event)) : undefined}
              style={{
                position: 'relative',
                width: `${board_width}px`,
                height: `${board_height}px`,
                backgroundColor: '#0b1a12',
                backgroundImage: 'radial-gradient(circle, rgba(80, 200, 120, 0.09) 1px, transparent 1.5px)',
                backgroundSize: '20px 20px',
              }}
            >
              <svg
                width={board_width}
                height={board_height}
                style={{ position: 'absolute', left: 0, top: 0, pointerEvents: 'none', zIndex: 0 }}
              >
                {links.map((link) => {
                  const ends = linkEnds(link);
                  if (!ends) {
                    return null;
                  }
                  const path = curve(ends[0], ends[1]);
                  return (
                    <g key={linkKey(link)}>
                      <path d={path} fill="none" stroke={PULSE} strokeWidth={2} />
                      <path
                        d={path}
                        fill="none"
                        stroke="transparent"
                        strokeWidth={10}
                        style={{ pointerEvents: armed ? 'none' : 'stroke', cursor: 'pointer' }}
                        onMouseDown={(event) => event.stopPropagation()}
                        onClick={() => act('link_remove', link)}
                      >
                        <title>Click to cut this wire</title>
                      </path>
                    </g>
                  );
                })}
                {!!preview && <path d={preview} fill="none" stroke={PULSE} strokeWidth={2} strokeDasharray="5 4" />}
              </svg>
              {chips.map(renderChip)}
            </div>
          </Box>
        </Stack.Item>
        <Stack.Item>
          <Box style={{ display: 'flex', fontSize: '11px', gap: '12px' }}>
            <Box bold color={armed ? 'good' : 'label'} style={{ whiteSpace: 'nowrap' }}>
              {board.status}
            </Box>
            <Box color="label" style={{ flexGrow: 1, textAlign: 'right' }}>
              {hint}
            </Box>
          </Box>
        </Stack.Item>
      </Stack>
    </Section>
  );
};
