"use client";
import { createContext, useContext, useEffect, useState } from "react";
import { onIdTokenChanged, signOut, type User } from "firebase/auth";
import { auth } from "@/lib/firebase";

type Session = {
  /** undefined while the saved sign-in is still being restored. */
  user: User | null | undefined;
  admin: boolean;
  /** M&E access (the MEL Lead). */
  mel: boolean;
  /** Fetches a fresh token, for right after admin access changes. */
  refresh: () => Promise<void>;
  signOut: () => Promise<void>;
};

const Ctx = createContext<Session>({
  user: undefined,
  admin: false,
  mel: false,
  refresh: async () => {},
  signOut: async () => {},
});

export const useSession = () => useContext(Ctx);

export function SessionProvider({ children }: { children: React.ReactNode }) {
  const [user, setUser] = useState<User | null | undefined>(undefined);
  const [admin, setAdmin] = useState(false);
  const [mel, setMel] = useState(false);

  useEffect(
    () =>
      onIdTokenChanged(auth, async (u) => {
        if (!u) {
          setAdmin(false);
          setUser(null);
          return;
        }
        // This only decides what to show. The server checks the claim again
        // on every request.
        const token = await u.getIdTokenResult();
        setAdmin(token.claims.admin === true);
        setMel(token.claims.mel === true);
        setUser(u);
      }),
    [],
  );

  return (
    <Ctx.Provider
      value={{
        user,
        admin,
        mel,
        refresh: async () => {
          await auth.currentUser?.getIdToken(true);
        },
        signOut: () => signOut(auth),
      }}
    >
      {children}
    </Ctx.Provider>
  );
}
