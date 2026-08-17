import { useState, useCallback } from "react";

export function useHistory<T>(initialState: T) {
  const [state, setState] = useState<T>(initialState);
  const [history, setHistory] = useState<T[]>([initialState]);
  const [pointer, setPointer] = useState(0);

  const set = useCallback(
    (newState: T | ((prev: T) => T)) => {
      const value = newState instanceof Function ? newState(state) : newState;

      // Se o valor for igual ao atual, não adiciona ao histórico
      if (JSON.stringify(value) === JSON.stringify(state)) return;

      const newHistory = history.slice(0, pointer + 1);
      newHistory.push(value);

      // Limita o histórico a 50 itens
      if (newHistory.length > 50) {
        newHistory.shift();
      } else {
        setPointer(newHistory.length - 1);
      }

      setHistory(newHistory);
      setState(value);
    },
    [history, pointer, state],
  );

  const undo = useCallback(() => {
    if (pointer > 0) {
      const newPointer = pointer - 1;
      setPointer(newPointer);
      setState(history[newPointer]);
    }
  }, [history, pointer]);

  const redo = useCallback(() => {
    if (pointer < history.length - 1) {
      const newPointer = pointer + 1;
      setPointer(newPointer);
      setState(history[newPointer]);
    }
  }, [history, pointer]);

  const reset = useCallback((newState: T) => {
    setState(newState);
    setHistory([newState]);
    setPointer(0);
  }, []);

  return {
    state,
    set,
    undo,
    redo,
    reset,
    canUndo: pointer > 0,
    canRedo: pointer < history.length - 1,
  };
}
