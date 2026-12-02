import { Box, Button, LabeledList, Section, Stack } from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';
import { SignalerBoard } from './common/SignalerBoard';

export const Wires = (props) => {
  const { act, data } = useBackend();

  const wires = data.wires || [];
  const statuses = data.status || [];
  const { programmer, can_mount_programmer } = data;
  const dynamicHeight = 56 + wires.length * 23 + (statuses.length ? 15 + statuses.length * 17 : 0);

  const wireList = (
    <Section
      fill
      scrollable
      buttons={
        !programmer &&
        can_mount_programmer && <Button content="Mount Controller" onClick={() => act('mount_programmer')} />
      }
    >
      <LabeledList>
        {wires.map((wire) => (
          <LabeledList.Item
            key={wire.seen_color}
            className="candystripe"
            label={wire.color_name}
            labelColor={wire.seen_color}
            color={wire.seen_color}
            buttons={
              <>
                <Button
                  compact={!!programmer}
                  content={wire.cut ? 'Mend' : 'Cut'}
                  onClick={() =>
                    act('cut', {
                      wire: wire.color,
                    })
                  }
                />
                <Button
                  compact={!!programmer}
                  content="Pulse"
                  onClick={() =>
                    act('pulse', {
                      wire: wire.color,
                    })
                  }
                />
                <Button
                  compact={!!programmer}
                  content={wire.attached ? 'Detach' : 'Attach'}
                  disabled={wire.program_output}
                  onClick={() =>
                    act('attach', {
                      wire: wire.color,
                    })
                  }
                />
                {!!programmer && (
                  <Button
                    compact
                    content={wire.program_output ? 'Unclip' : 'Clip'}
                    selected={wire.program_output}
                    tooltip="Clip the board to this wire so its Pulse Wire chips can pulse it"
                    disabled={programmer.armed || wire.attached}
                    onClick={() => act('program_clip', { wire: wire.color })}
                  />
                )}
              </>
            }
          >
            {!!wire.wire && <i>({wire.wire})</i>}
          </LabeledList.Item>
        ))}
      </LabeledList>
    </Section>
  );

  const statusList = !!statuses.length && (
    <Stack.Item>
      <Section>
        {statuses.map((status) => (
          <Box key={status} color="lightgray" fontSize={programmer ? '11px' : null}>
            {status}
          </Box>
        ))}
      </Section>
    </Stack.Item>
  );

  if (programmer) {
    return (
      <Window width={1080} height={720}>
        <Window.Content>
          <Stack fill>
            <Stack.Item width="300px">
              <Stack fill vertical>
                <Stack.Item grow>{wireList}</Stack.Item>
                {statusList}
              </Stack>
            </Stack.Item>
            <Stack.Item grow>
              <SignalerBoard act={act} board={programmer} wires={wires} />
            </Stack.Item>
          </Stack>
        </Window.Content>
      </Window>
    );
  }

  return (
    <Window width={350} height={dynamicHeight + (can_mount_programmer ? 35 : 0)}>
      <Window.Content>
        <Stack fill vertical>
          <Stack.Item grow>{wireList}</Stack.Item>
          {statusList}
        </Stack>
      </Window.Content>
    </Window>
  );
};
